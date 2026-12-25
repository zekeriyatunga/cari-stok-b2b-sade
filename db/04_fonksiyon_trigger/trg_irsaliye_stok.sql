-- Tetikleyici: trg_irsaliye_stok
-- Modül: M9 Lojistik ve irsaliye | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_irsaliye_stok"
-- Gereksinim: 43, 60, 64, 65 ve 78 numaralı tablolar ile trg_stok_hareket_bakiye (Bu-09).
--
-- Irsaliye_Detaylari eklendiğinde kaynak lokasyon doluysa çıkış hareketi yazar:
--   SEVK -> SATIS_CIKIS, IADE -> IADE_CIKIS.
-- Mal kabulde teslim_alinan_miktar boştan doluya geçtiğinde ve hedef lokasyon doluysa
-- giriş hareketi yazar:
--   SEVK -> ALIS_GIRIS, IADE -> IADE_GIRIS.
-- SEVK irsaliyesinde sipariş kalemine bağlı aktif rezervasyon, çıkış hareketi yazılmadan
-- önce SEVK durumuna çekilir; böylece tüm rezerve miktar sevk edilirken bakiye kısıtı korunur.

CREATE OR REPLACE FUNCTION fn_irsaliye_stok()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Stok_Hareketleri ve Stok_Rezervasyonlari tablolarına yazma yetkisi yok (db/05_yetkiler)
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_irsaliye_tipi VARCHAR(5);
    v_hareket_kodu VARCHAR(20);
    v_hareket_tipi_id SMALLINT;
    v_kullanici_id INT;
BEGIN
    SELECT irsaliye_tipi INTO v_irsaliye_tipi
      FROM Irsaliyeler
     WHERE irsaliye_id = NEW.irsaliye_id;

    IF TG_OP = 'INSERT' AND NEW.kaynak_lokasyon_id IS NOT NULL THEN
        v_kullanici_id := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
        IF v_kullanici_id IS NULL THEN
            RAISE EXCEPTION 'İrsaliye stok çıkışı yazılamadı: app.kullanici_id ayarlanmamış'
                USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
        END IF;

        -- Tüm rezerve stok sevk edilirken fiziksel < rezerve hatasını önlemek için önce rezervasyonu kapat
        IF NEW.siparis_detay_id IS NOT NULL AND v_irsaliye_tipi = 'SEVK' THEN
            UPDATE Stok_Rezervasyonlari
               SET durum = 'SEVK'
             WHERE siparis_detay_id = NEW.siparis_detay_id
               AND lokasyon_id = NEW.kaynak_lokasyon_id
               AND lot_id IS NOT DISTINCT FROM NEW.lot_id
               AND durum = 'AKTIF';
        END IF;

        v_hareket_kodu := CASE WHEN v_irsaliye_tipi = 'SEVK' THEN 'SATIS_CIKIS' ELSE 'IADE_CIKIS' END;
        SELECT hareket_tipi_id INTO v_hareket_tipi_id
          FROM Hareket_Tipleri
         WHERE kod = v_hareket_kodu;

        INSERT INTO Stok_Hareketleri (
            hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
            irsaliye_detay_id, kullanici_id
        )
        VALUES (
            v_hareket_tipi_id, NEW.varyant_id, NEW.kaynak_lokasyon_id, NEW.lot_id, NEW.miktar,
            NEW.irsaliye_detay_id, v_kullanici_id
        );
    END IF;

    IF TG_OP = 'UPDATE'
       AND OLD.teslim_alinan_miktar IS NULL
       AND NEW.teslim_alinan_miktar IS NOT NULL
       AND NEW.teslim_alinan_miktar > 0
       AND NEW.hedef_lokasyon_id IS NOT NULL THEN

        v_kullanici_id := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
        IF v_kullanici_id IS NULL THEN
            RAISE EXCEPTION 'İrsaliye mal kabul girişi yazılamadı: app.kullanici_id ayarlanmamış'
                USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
        END IF;

        v_hareket_kodu := CASE WHEN v_irsaliye_tipi = 'SEVK' THEN 'ALIS_GIRIS' ELSE 'IADE_GIRIS' END;
        SELECT hareket_tipi_id INTO v_hareket_tipi_id
          FROM Hareket_Tipleri
         WHERE kod = v_hareket_kodu;

        INSERT INTO Stok_Hareketleri (
            hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
            irsaliye_detay_id, kullanici_id
        )
        VALUES (
            v_hareket_tipi_id, NEW.varyant_id, NEW.hedef_lokasyon_id, NEW.lot_id, NEW.teslim_alinan_miktar,
            NEW.irsaliye_detay_id, v_kullanici_id
        );
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_irsaliye_stok_cikis
AFTER INSERT ON Irsaliye_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_irsaliye_stok();

CREATE TRIGGER trg_irsaliye_stok_giris
AFTER UPDATE OF teslim_alinan_miktar ON Irsaliye_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_irsaliye_stok();
