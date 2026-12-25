CREATE OR REPLACE FUNCTION fn_sayim_onay()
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

    IF OLD.durum <> 'ACIK' THEN
        RAISE EXCEPTION 'Sayım (%) % durumunda, durumu değiştirilemez; düzeltme yeni sayımla yapılır',
            NEW.sayim_no, OLD.durum;
    END IF;

    IF NEW.durum <> 'ONAYLANDI' THEN
        RETURN NULL;
    END IF;

    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Sayım hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    IF EXISTS (SELECT 1
                 FROM Stok_Sayim_Detaylari d
                 JOIN Depo_Lokasyonlari l ON l.lokasyon_id = d.lokasyon_id
                 JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
                WHERE d.sayim_id = NEW.sayim_id
                  AND b.depo_id <> NEW.depo_id) THEN
        RAISE EXCEPTION 'Sayım (%) onaylanamaz: sayılan depoda olmayan lokasyon satırı var', NEW.sayim_no;
    END IF;

    INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                  sayim_detay_id, kullanici_id)
    SELECT t.hareket_tipi_id, d.varyant_id, d.lokasyon_id, d.lot_id, abs(d.fark), d.sayim_detay_id, v_kullanici_id
      FROM Stok_Sayim_Detaylari d
      JOIN Hareket_Tipleri t ON t.kod = CASE WHEN d.fark > 0 THEN 'SAYIM_FAZLA' ELSE 'SAYIM_EKSIK' END
     WHERE d.sayim_id = NEW.sayim_id
       AND d.fark <> 0
     ORDER BY d.sayim_detay_id;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_sayim_onay
AFTER UPDATE OF durum ON Stok_Sayimlari
FOR EACH ROW
EXECUTE FUNCTION fn_sayim_onay();
