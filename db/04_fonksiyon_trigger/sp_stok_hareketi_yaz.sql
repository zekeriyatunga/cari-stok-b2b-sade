-- Prosedür: sp_stok_hareketi_yaz(lokasyon, varyant, lot, yon, miktar, birim_maliyet)
-- Modül: M11 Depo işlemleri ve stok defteri | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "sp_stok_hareketi_yaz"
-- Gereksinim: 13, 18, 39-41, 43, 44, 47, 76-78 numaralı tablolar.
--
-- Stok giriş/çıkış ekranı stok defterine doğrudan yazamaz (Zk-06: uygulama rolüne Stok_Hareketleri yetkisi yok).
-- Bu prosedür SECURITY DEFINER ile çalışır ve elle yapılan düzeltmeyi kaynak belgesiyle birlikte yazar:
--   1) ONAYLANDI durumunda bir SPOT sayım başlığı (Stok_Sayimlari, sayim_no = MAN-000123),
--   2) sayım satırı: sistem miktarı o anki fiziksel miktar, sayılan = sistem ± miktar (fark kendiliğinden hesaplanır),
--   3) Stok_Hareketleri satırı: giriş SAYIM_FAZLA, çıkış SAYIM_EKSIK, kaynağı bu sayım satırı.
-- Üçü aynı transaction'dadır: biri hata verirse hiçbiri yazılmaz, kaynaksız hareket ya da hareketsiz sayım kalmaz.
-- Sayım başlığı doğrudan ONAYLANDI eklenir; trg_sayim_onay yalnızca durum güncellemesinde çalıştığı için
-- aynı fark ikinci kez harekete dönüşmez. Stok_Bakiyeleri'ni hareket tetikleyicisi (trg_stok_hareket_bakiye) günceller.
-- İrsaliye kaynaklı hareketler bu prosedürle değil, irsaliye kalemi eklenince trg_irsaliye_stok ile yazılır.
--
-- Kim yapıyor: app.kullanici_id oturum değişkeni (Flask her istekte ayarlar). Kullanıcı yalnızca
-- kendi işletmesinin deposundaki bir lokasyona hareket yazabilir.
-- Kullanım:  CALL sp_stok_hareketi_yaz(lokasyon_id, varyant_id, lot_id, 'GIRIS' | 'CIKIS', miktar, birim_maliyet, NULL);

CREATE OR REPLACE PROCEDURE sp_stok_hareketi_yaz(
    p_lokasyon_id INT,
    p_varyant_id INT,
    p_lot_id INT,
    p_yon VARCHAR,
    p_miktar NUMERIC,
    p_birim_maliyet NUMERIC DEFAULT NULL,
    INOUT p_hareket_id BIGINT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
    v_kullanici_isletme_id INT;
    v_depo_id INT;
    v_depo_isletme_id INT;
    v_fiziksel NUMERIC(14,3) := 0;
    v_kullanilabilir NUMERIC(14,3) := 0;
    v_sayim_id INT;
    v_sayim_detay_id INT;
BEGIN
    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Stok hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;
    IF p_yon IS NULL OR p_yon NOT IN ('GIRIS', 'CIKIS') THEN
        RAISE EXCEPTION 'Hareket yönü GIRIS ya da CIKIS olmalı (verilen: %)', p_yon;
    END IF;
    IF p_miktar IS NULL OR p_miktar <= 0 THEN
        RAISE EXCEPTION 'Hareket miktarı sıfırdan büyük olmalı (verilen: %)', p_miktar;
    END IF;

    SELECT isletme_id INTO v_kullanici_isletme_id
      FROM Kullanicilar
     WHERE kullanici_id = v_kullanici_id AND aktif_mi;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Stok hareketi yazılamadı: kullanıcı (kullanici_id=%) yok ya da pasif', v_kullanici_id;
    END IF;

    -- Lokasyon -> bölge -> depo -> şube -> işletme
    SELECT d.depo_id, s.isletme_id INTO v_depo_id, v_depo_isletme_id
      FROM Depo_Lokasyonlari l
      JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
      JOIN Depolar d ON d.depo_id = b.depo_id
      JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
     WHERE l.lokasyon_id = p_lokasyon_id AND l.aktif_mi;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Lokasyon bulunamadı ya da pasif (lokasyon_id=%)', p_lokasyon_id;
    END IF;
    IF v_depo_isletme_id <> v_kullanici_isletme_id THEN
        RAISE EXCEPTION 'Lokasyon (lokasyon_id=%) kullanıcının işletmesine ait değil', p_lokasyon_id;
    END IF;

    -- Bakiye satırı kilitlenir: aynı rafa aynı anda yazan ikinci işlem eski miktarı okumasın
    SELECT fiziksel_miktar, kullanilabilir_miktar INTO v_fiziksel, v_kullanilabilir
      FROM Stok_Bakiyeleri
     WHERE varyant_id = p_varyant_id
       AND lokasyon_id = p_lokasyon_id
       AND lot_id IS NOT DISTINCT FROM p_lot_id
       FOR UPDATE;
    v_fiziksel := COALESCE(v_fiziksel, 0);
    v_kullanilabilir := COALESCE(v_kullanilabilir, 0);

    -- Rezerve edilmiş stok elle çıkılamaz; rezervasyon sipariş sevkinde serbest kalır
    IF p_yon = 'CIKIS' AND p_miktar > v_kullanilabilir THEN
        RAISE EXCEPTION 'Yetersiz stok: kullanılabilir %, çıkılmak istenen %', v_kullanilabilir, p_miktar;
    END IF;

    v_sayim_id := nextval(pg_get_serial_sequence('stok_sayimlari', 'sayim_id'));
    INSERT INTO Stok_Sayimlari (sayim_id, sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum)
    VALUES (v_sayim_id, 'MAN-' || lpad(v_sayim_id::TEXT, 6, '0'), v_depo_id, 'SPOT', v_kullanici_id, now(), 'ONAYLANDI');

    INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar)
    VALUES (v_sayim_id, p_lokasyon_id, p_varyant_id, p_lot_id, v_fiziksel,
            v_fiziksel + CASE WHEN p_yon = 'GIRIS' THEN p_miktar ELSE -p_miktar END)
    RETURNING sayim_detay_id INTO v_sayim_detay_id;

    INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, birim_maliyet,
                                  sayim_detay_id, kullanici_id)
    VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri
              WHERE kod = CASE WHEN p_yon = 'GIRIS' THEN 'SAYIM_FAZLA' ELSE 'SAYIM_EKSIK' END),
            p_varyant_id, p_lokasyon_id, p_lot_id, p_miktar, p_birim_maliyet,
            v_sayim_detay_id, v_kullanici_id)
    RETURNING hareket_id INTO p_hareket_id;
END;
$$;
