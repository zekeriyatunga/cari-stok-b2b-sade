-- Tetikleyici: trg_siparis_onay (ve önündeki risk kontrolü trg_siparis_onay_risk)
-- Modül: M8 Sipariş | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_siparis_onay"
-- Gereksinim: 25, 28, 47, 55, 56, 57, 60, 93 numaralı tablolar; vw_fefo_envanter (Bu-14), trg_rezervasyon_bakiye (Zk-02),
--             vw_cari_bakiye (Em-12), fn_birim_cevir.
--
-- Sipariş stok rezerve etmeyen bir durumdan (TASLAK, ONAY_BEKLIYOR) rezerve eden bir duruma (ONAYLANDI ...) geçince:
--   1) BEFORE: cari risk limiti kontrol edilir (stok ayrılmadan önce; limit aşılırsa hiçbir şey ayrılmaz).
--   2) AFTER : her kalemin temel birimdeki miktarı, satıcının stoğundan vw_fefo_envanter sırasıyla (son kullanma tarihi
--      en yakın lot önce) rezerve edilir; lot takibi olmayan ürünlerde lotsuz bakiye kullanılır. Bakiye satırları
--      SELECT ... FOR UPDATE ile kilitlenir; stok yetmezse istisna fırlatılır ve durum değişikliği dahil her şey geri alınır.
-- Rezerve eden durumdan rezerve etmeyen bir duruma (IPTAL, TAMAMLANDI) geçince kalan AKTIF rezervasyonlar IPTAL olur.
-- Bakiyedeki rezerve_miktar'ı trg_rezervasyon_bakiye günceller.

-- 1) Risk kontrolü. trg_cari_risk_kontrol (Em-12) tutar ve taraf değişikliklerinde çalışır, durum değişikliğinde çalışmaz;
--    ona durum_id eklenseydi iptal gibi geçişler de engellenebilirdi. Bu yüzden aynı hesap yalnızca
--    rezerve eden duruma girişte burada yapılır: mevcut cari bakiye + sipariş tutarı > toplam limit ise reddedilir.
CREATE OR REPLACE FUNCTION fn_siparis_onay_risk()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_toplam_limit NUMERIC(16,2);
    v_engelle_mi BOOLEAN;
    v_bakiye NUMERIC(15,2);
BEGIN
    IF (SELECT stok_rezerve_eder_mi FROM Siparis_Durumlari WHERE durum_id = OLD.durum_id)
       OR NOT (SELECT stok_rezerve_eder_mi FROM Siparis_Durumlari WHERE durum_id = NEW.durum_id) THEN
        RETURN NEW;
    END IF;

    SELECT toplam_limit, siparis_engelle_mi INTO v_toplam_limit, v_engelle_mi
      FROM Cari_Risk_Limitleri
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id = NEW.alici_isletme_id
       AND para_birimi_id = NEW.para_birimi_id;

    IF NOT FOUND OR NOT v_engelle_mi THEN
        RETURN NEW;
    END IF;

    SELECT COALESCE(bakiye, 0) INTO v_bakiye
      FROM vw_cari_bakiye
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id = NEW.alici_isletme_id
       AND para_birimi_id = NEW.para_birimi_id;
    v_bakiye := COALESCE(v_bakiye, 0);

    IF v_bakiye + NEW.genel_toplam > v_toplam_limit THEN
        RAISE EXCEPTION 'Sipariş (%) onaylanamaz: cari risk limiti aşılıyor (bakiye %, sipariş %, limit %)',
            NEW.siparis_no, v_bakiye, NEW.genel_toplam, v_toplam_limit;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_siparis_onay_risk
BEFORE UPDATE OF durum_id ON Siparisler
FOR EACH ROW
WHEN (OLD.durum_id IS DISTINCT FROM NEW.durum_id)
EXECUTE FUNCTION fn_siparis_onay_risk();

-- 2) Rezervasyon
CREATE OR REPLACE FUNCTION fn_siparis_onay()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Stok_Rezervasyonlari'na yazma yetkisi yok (db/05_yetkiler); rezervasyonu fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_eski_rezerve BOOLEAN;
    v_yeni_rezerve BOOLEAN;
    v_kalem RECORD;
    v_aday RECORD;
    v_kalan NUMERIC(14,3);
    v_kullanilabilir NUMERIC(14,3);
    v_ayrilan NUMERIC(14,3);
BEGIN
    SELECT stok_rezerve_eder_mi INTO v_eski_rezerve FROM Siparis_Durumlari WHERE durum_id = OLD.durum_id;
    SELECT stok_rezerve_eder_mi INTO v_yeni_rezerve FROM Siparis_Durumlari WHERE durum_id = NEW.durum_id;

    -- Rezerve eden durumdan çıkış (iptal ya da tamamlanma): sevk edilmemiş rezervasyonlar serbest bırakılır
    IF v_eski_rezerve AND NOT v_yeni_rezerve THEN
        UPDATE Stok_Rezervasyonlari r
           SET durum = 'IPTAL'
          FROM Siparis_Detaylari sd
         WHERE sd.siparis_detay_id = r.siparis_detay_id
           AND sd.siparis_id = NEW.siparis_id
           AND r.durum = 'AKTIF';
        RETURN NULL;
    END IF;

    IF v_eski_rezerve OR NOT v_yeni_rezerve THEN
        RETURN NULL;  -- rezerve eden durumlar arasında geçiş ya da rezerve etmeyen durumlar arasında geçiş
    END IF;

    FOR v_kalem IN
        SELECT sd.siparis_detay_id, sd.varyant_id, v.sku,
               fn_birim_cevir(v.urun_id, sd.birim_id, sd.miktar)
                 - COALESCE((SELECT SUM(r.miktar) FROM Stok_Rezervasyonlari r
                              WHERE r.siparis_detay_id = sd.siparis_detay_id
                                AND r.durum IN ('AKTIF', 'SEVK')), 0) AS ihtiyac
          FROM Siparis_Detaylari sd
          JOIN Urun_Varyantlari v ON v.varyant_id = sd.varyant_id
         WHERE sd.siparis_id = NEW.siparis_id
         ORDER BY sd.siparis_detay_id
    LOOP
        v_kalan := v_kalem.ihtiyac;
        CONTINUE WHEN v_kalan <= 0;

        -- Adaylar: satıcının bu varyanttaki FEFO lotları ve lotsuz bakiyeleri. Satırlar stok_id sırasıyla kilitlenir
        -- (aynı anda onaylanan iki sipariş aynı sırayla kilitleyeceği için kilitlenme döngüsü oluşmaz).
        PERFORM 1
           FROM Stok_Bakiyeleri sb
          WHERE sb.stok_id IN (SELECT f.stok_id FROM vw_fefo_envanter f
                                WHERE f.isletme_id = NEW.satici_isletme_id AND f.varyant_id = v_kalem.varyant_id
                               UNION ALL
                               SELECT b.stok_id FROM Stok_Bakiyeleri b
                                 JOIN Depo_Lokasyonlari l ON l.lokasyon_id = b.lokasyon_id
                                 JOIN Depo_Bolgeleri bo ON bo.bolge_id = l.bolge_id
                                 JOIN Depolar d ON d.depo_id = bo.depo_id
                                 JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
                                WHERE s.isletme_id = NEW.satici_isletme_id AND b.varyant_id = v_kalem.varyant_id
                                  AND b.lot_id IS NULL AND b.kullanilabilir_miktar > 0)
          ORDER BY sb.stok_id
            FOR UPDATE;

        FOR v_aday IN
            SELECT f.stok_id, f.lokasyon_id, f.lot_id, f.son_kullanma_tarihi AS skt
              FROM vw_fefo_envanter f
             WHERE f.isletme_id = NEW.satici_isletme_id AND f.varyant_id = v_kalem.varyant_id
            UNION ALL
            SELECT b.stok_id, b.lokasyon_id, NULL, NULL
              FROM Stok_Bakiyeleri b
              JOIN Depo_Lokasyonlari l ON l.lokasyon_id = b.lokasyon_id
              JOIN Depo_Bolgeleri bo ON bo.bolge_id = l.bolge_id
              JOIN Depolar d ON d.depo_id = bo.depo_id
              JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
             WHERE s.isletme_id = NEW.satici_isletme_id AND b.varyant_id = v_kalem.varyant_id
               AND b.lot_id IS NULL AND b.kullanilabilir_miktar > 0
             ORDER BY skt ASC NULLS LAST, lot_id, stok_id
        LOOP
            EXIT WHEN v_kalan <= 0;
            -- Kilitten sonra güncel kullanılabilir miktar okunur (başka işlem az önce ayırmış olabilir)
            SELECT kullanilabilir_miktar INTO v_kullanilabilir FROM Stok_Bakiyeleri WHERE stok_id = v_aday.stok_id;
            v_ayrilan := LEAST(v_kullanilabilir, v_kalan);
            IF v_ayrilan > 0 THEN
                INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar)
                VALUES (v_kalem.siparis_detay_id, v_aday.lokasyon_id, v_aday.lot_id, v_ayrilan);
                v_kalan := v_kalan - v_ayrilan;
            END IF;
        END LOOP;

        IF v_kalan > 0 THEN
            RAISE EXCEPTION 'Sipariş (%) onaylanamaz: % için yeterli stok yok (istenen %, eksik %)',
                NEW.siparis_no, v_kalem.sku, v_kalem.ihtiyac, v_kalan
                USING HINT = 'Yalnızca ONAYLI, son kullanma tarihi geçmemiş lotlar rezerve edilir.';
        END IF;
    END LOOP;

    RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER trg_siparis_onay
AFTER UPDATE OF durum_id ON Siparisler
FOR EACH ROW
WHEN (OLD.durum_id IS DISTINCT FROM NEW.durum_id)
EXECUTE FUNCTION fn_siparis_onay();
