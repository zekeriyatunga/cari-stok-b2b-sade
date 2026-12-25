-- Tetikleyici: trg_odeme_cari
-- Modül: M13 Finans ve cari | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_odeme_cari"
-- Gereksinim: 88 ve 92 numaralı tablolar.
--
-- Onaylı ödeme, parayı alan (alacaklı) ile ödeyen (borçlu) arasındaki cari bakiyeyi alacak kaydıyla düşürür.
--   INSERT, durum ONAYLANDI : tek alacak kaydı.  INSERT, durum IPTAL: cariye bir şey yazılmaz.
--   ONAYLANDI -> IPTAL      : aynı tutarda tek ters kayıt (borç olarak, ters_kayit_mi = TRUE).
-- Kayıt silinmez ve düzeltilmez; UQ(odeme_id, ters_kayit_mi) bir ödemenin cariye ikinci kez yazılmasını engeller.
-- İptal edilmiş ödeme yeniden onaylanamaz.

CREATE OR REPLACE FUNCTION fn_odeme_cari()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Cari_Hareketler'e doğrudan yazma yetkisi olmayacak; kaydı fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.durum = 'ONAYLANDI' THEN
            INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, odeme_id, ters_kayit_mi,
                                         para_birimi_id, borc_tutari, alacak_tutari, kur_degeri)
            VALUES (NEW.alan_isletme_id, NEW.odeyen_isletme_id, NEW.odeme_id, FALSE,
                    NEW.para_birimi_id, 0, NEW.tutar, NEW.kur_degeri);
        END IF;
        RETURN NULL;
    END IF;

    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İptal edilmiş ödeme (%) yeniden onaylanamaz; yeni ödeme girilmelidir', NEW.odeme_no;
    END IF;

    -- ONAYLANDI -> IPTAL: onaydaki kaydın tutarı aynen geri alınır
    INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, odeme_id, ters_kayit_mi,
                                 para_birimi_id, borc_tutari, alacak_tutari, kur_degeri)
    SELECT alacakli_isletme_id, borclu_isletme_id, odeme_id, TRUE,
           para_birimi_id, alacak_tutari, borc_tutari, kur_degeri
      FROM Cari_Hareketler
     WHERE odeme_id = NEW.odeme_id
       AND NOT ters_kayit_mi;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;

CREATE TRIGGER trg_odeme_cari
AFTER INSERT OR UPDATE OF durum ON Odemeler
FOR EACH ROW
EXECUTE FUNCTION fn_odeme_cari();
