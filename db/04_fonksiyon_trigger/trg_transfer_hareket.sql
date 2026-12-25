CREATE OR REPLACE FUNCTION fn_transfer_hareket()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
BEGIN
    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum IN ('TAMAM', 'IPTAL')
       OR (OLD.durum = 'YOLDA' AND NEW.durum <> 'TAMAM')
       OR (NEW.durum = 'TAMAM' AND OLD.durum <> 'YOLDA') THEN
        RAISE EXCEPTION 'Transfer (%) % durumundan % durumuna geçemez', NEW.transfer_no, OLD.durum, NEW.durum;
    END IF;

    IF NEW.durum NOT IN ('YOLDA', 'TAMAM') THEN
        RETURN NULL;
    END IF;

    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Transfer hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    IF NEW.durum = 'YOLDA' THEN
        INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                      transfer_detay_id, kullanici_id)
        SELECT (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'TRANSFER_CIKIS'),
               varyant_id, kaynak_lokasyon_id, lot_id, gonderilen_miktar, transfer_detay_id, v_kullanici_id
          FROM Transfer_Detaylari
         WHERE transfer_id = NEW.transfer_id
         ORDER BY transfer_detay_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Transfer (%) yola çıkamaz: kalemi yok', NEW.transfer_no;
        END IF;
    ELSE
        IF EXISTS (SELECT 1 FROM Transfer_Detaylari
                    WHERE transfer_id = NEW.transfer_id
                      AND (teslim_alinan_miktar IS NULL
                           OR (teslim_alinan_miktar > 0 AND hedef_lokasyon_id IS NULL))) THEN
            RAISE EXCEPTION 'Transfer (%) tamamlanamaz: teslim alınan miktarı ya da hedef lokasyonu girilmemiş kalem var',
                NEW.transfer_no;
        END IF;

        INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                      transfer_detay_id, kullanici_id)
        SELECT (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'TRANSFER_GIRIS'),
               varyant_id, hedef_lokasyon_id, lot_id, teslim_alinan_miktar, transfer_detay_id, v_kullanici_id
          FROM Transfer_Detaylari
         WHERE transfer_id = NEW.transfer_id
           AND teslim_alinan_miktar > 0
         ORDER BY transfer_detay_id;
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_transfer_hareket
AFTER UPDATE OF durum ON Depo_Transferleri
FOR EACH ROW
EXECUTE FUNCTION fn_transfer_hareket();
