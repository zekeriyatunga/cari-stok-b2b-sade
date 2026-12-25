-- Tetikleyici: trg_belge_toplam (Teklif_Detaylari, Siparis_Detaylari ve Fatura_Detaylari)
-- Modül: M7, M8 ve M12 | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_belge_toplam"
-- Gereksinim: 51, 52, 56, 57, 79 ve 80 numaralı tablolar.
--
-- Kalem eklenince, değişince ya da silinince başlıktaki genel_toplam'ı kalemlerden yeniden hesaplar (istisna a).
-- Hangi belgenin kalemi olduğu TG_TABLE_NAME ile ayırt edilir. Her kalem kuruşa yuvarlanır, sonra toplanır.
--   Teklif ve sipariş kalemi = miktar x birim_fiyat x (1 - iskonto) x (1 + KDV)
--   Fatura kalemi            = matrah x (1 + KDV x (1 - tevkifat)),  matrah = miktar x birim_fiyat x (1 - iskonto)
-- Tevkifat KDV'nin alıcı tarafından kesilip vergi dairesine yatırılan kısmıdır (ör. 5/10 tevkifat = %50);
-- satıcıya ödenecek tutardan düşer. Faturanın genel_toplam'ı bu yüzden tevkifatlı KDV dahil tutardır.

CREATE OR REPLACE FUNCTION fn_belge_toplam()
RETURNS trigger
LANGUAGE plpgsql
-- Kullanıcı rollerinde genel_toplam için UPDATE yetkisi olmayacak; sütunu fonksiyon sahibinin yetkisi günceller
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_baslik_id INT;
    v_basliklar INT[];
BEGIN
    -- Kalem bir belgeden diğerine taşınırsa (UPDATE) iki başlık da yeniden hesaplanır
    IF TG_TABLE_NAME = 'teklif_detaylari' THEN
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.teklif_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.teklif_id; END IF;
    ELSIF TG_TABLE_NAME = 'siparis_detaylari' THEN
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.siparis_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.siparis_id; END IF;
    ELSE
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.fatura_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.fatura_id; END IF;
    END IF;

    -- Küçük kimlikten büyüğe gidilir; iki oturum başlıkları ters sırada kilitleyip birbirini bekletmesin
    FOR v_baslik_id IN SELECT DISTINCT b FROM unnest(v_basliklar) AS b ORDER BY b LOOP
        -- Önce başlık kilitlenir: aynı belgeye aynı anda kalem ekleyen ikinci oturum burada bekler,
        -- kilit açılınca birincinin kalemini de görerek toplar.
        IF TG_TABLE_NAME = 'teklif_detaylari' THEN
            PERFORM 1 FROM Teklifler WHERE teklif_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Teklifler
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100), 2)), 0)
                         FROM Teklif_Detaylari d
                        WHERE d.teklif_id = v_baslik_id)
             WHERE teklif_id = v_baslik_id;
        ELSIF TG_TABLE_NAME = 'siparis_detaylari' THEN
            PERFORM 1 FROM Siparisler WHERE siparis_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Siparisler
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100), 2)), 0)
                         FROM Siparis_Detaylari d
                        WHERE d.siparis_id = v_baslik_id)
             WHERE siparis_id = v_baslik_id;
        ELSE
            PERFORM 1 FROM Faturalar WHERE fatura_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Faturalar
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100 * (1 - d.tevkifat_orani / 100)), 2)), 0)
                         FROM Fatura_Detaylari d
                        WHERE d.fatura_id = v_baslik_id)
             WHERE fatura_id = v_baslik_id;
        END IF;
    END LOOP;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;

CREATE OR REPLACE TRIGGER trg_belge_toplam
AFTER INSERT OR UPDATE OR DELETE ON Teklif_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_belge_toplam();

CREATE OR REPLACE TRIGGER trg_belge_toplam
AFTER INSERT OR UPDATE OR DELETE ON Siparis_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_belge_toplam();

CREATE OR REPLACE TRIGGER trg_belge_toplam
AFTER INSERT OR UPDATE OR DELETE ON Fatura_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_belge_toplam();
