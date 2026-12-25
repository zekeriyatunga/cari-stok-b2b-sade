-- Tetikleyici: trg_fatura_onay_cari
-- Modül: M12 Fatura ve M13 Finans ve cari | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_fatura_onay_cari"
-- Gereksinim: 79, 80 ve 92 numaralı tablolar, trg_belge_toplam (genel_toplam'ı hesaplar).
--
-- Fatura cariye yalnızca onaylanınca yazılır; TASLAK fatura değiştirilebilir olduğu için cariyi etkilemez.
--   TASLAK -> ONAYLANDI : tek cari kayıt. SATIS, FIYAT_FARKI, KUR_FARKI alıcıyı borçlandırır;
--                         IADE faturasında düzenleyen eski alıcıdır, eski satıcıya karşı borcu alacak olarak düşer.
--   ONAYLANDI -> IPTAL  : aynı tutarda tek ters kayıt (borç ve alacak yer değiştirir, ters_kayit_mi = TRUE).
--   TASLAK -> IPTAL     : cari kaydı yoktur, bir şey yazılmaz.
-- Kayıt silinmez ve düzeltilmez; UQ(fatura_id, ters_kayit_mi) bir faturanın cariye ikinci kez yazılmasını engeller.
-- Onaylı fatura taslağa dönemez, iptal edilmiş fatura yeniden açılamaz.

CREATE OR REPLACE FUNCTION fn_fatura_onay_cari()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Cari_Hareketler'e doğrudan yazma yetkisi olmayacak; kaydı fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_alacakli_id INT;
    v_borclu_id INT;
    v_iade BOOLEAN := (NEW.fatura_tipi = 'IADE');
BEGIN
    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum = 'ONAYLANDI' AND NEW.durum = 'TASLAK' THEN
        RAISE EXCEPTION 'Onaylanmış fatura (%) taslağa döndürülemez; iptal edilip yeniden kesilmelidir', NEW.fatura_no;
    END IF;
    IF OLD.durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İptal edilmiş fatura (%) yeniden açılamaz', NEW.fatura_no;
    END IF;

    -- Cari çift her zaman satıcı (alacaklı) - alıcı (borçlu) yönündedir
    IF v_iade THEN
        v_alacakli_id := NEW.alici_isletme_id;
        v_borclu_id := NEW.duzenleyen_isletme_id;
    ELSE
        v_alacakli_id := NEW.duzenleyen_isletme_id;
        v_borclu_id := NEW.alici_isletme_id;
    END IF;

    IF NEW.durum = 'ONAYLANDI' THEN
        IF NEW.genel_toplam <= 0 THEN
            RAISE EXCEPTION 'Fatura (%) onaylanamadı: kalemi yok ya da toplamı sıfır', NEW.fatura_no;
        END IF;

        INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi,
                                     para_birimi_id, borc_tutari, alacak_tutari, kur_degeri, vade_tarihi)
        VALUES (v_alacakli_id, v_borclu_id, NEW.fatura_id, FALSE, NEW.para_birimi_id,
                CASE WHEN v_iade THEN 0 ELSE NEW.genel_toplam END,
                CASE WHEN v_iade THEN NEW.genel_toplam ELSE 0 END,
                NEW.kur_degeri, NEW.vade_tarihi);

    ELSIF NEW.durum = 'IPTAL' AND OLD.durum = 'ONAYLANDI' THEN
        -- Ters kayıt, onaydaki kaydın tutarını aynen geri alır (fatura sonradan değişmiş olsa bile)
        INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi,
                                     para_birimi_id, borc_tutari, alacak_tutari, kur_degeri, vade_tarihi)
        SELECT alacakli_isletme_id, borclu_isletme_id, fatura_id, TRUE,
               para_birimi_id, alacak_tutari, borc_tutari, kur_degeri, vade_tarihi
          FROM Cari_Hareketler
         WHERE fatura_id = NEW.fatura_id
           AND NOT ters_kayit_mi;
    END IF;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;

CREATE TRIGGER trg_fatura_onay_cari
AFTER UPDATE OF durum ON Faturalar
FOR EACH ROW
EXECUTE FUNCTION fn_fatura_onay_cari();
