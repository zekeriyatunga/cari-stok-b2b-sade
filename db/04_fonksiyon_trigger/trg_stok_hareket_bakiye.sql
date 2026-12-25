-- Tetikleyici: trg_stok_hareket_bakiye
-- Modül: M6 Depo yapısı ve envanter | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_stok_hareket_bakiye"
-- Gereksinim: 43, 47 ve 78 numaralı tablolar.
--
-- Stok_Hareketleri tablosuna her yeni satır eklendiğinde (AFTER INSERT), hareket tipinin
-- yönüne (+1 veya -1) göre Stok_Bakiyeleri tablosundaki fiziksel_miktar sütununu günceller.
-- Fiziksel miktar eksiye düşerse chk_stok_bakiyeleri_fiziksel CHECK kısıtı hata verir ve
-- işlem geri alınır. rezerve_miktar (Zk-02) ve kullanilabilir_miktar (hesaplanan sütun)
-- bu tetikleyicide değiştirilmez.

CREATE OR REPLACE FUNCTION fn_stok_hareket_bakiye()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Stok_Bakiyeleri'ne yazma yetkisi yok (db/05_yetkiler); bakiyeyi fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_yon SMALLINT;
    v_degisim NUMERIC(14,3);
BEGIN
    SELECT yon INTO v_yon
      FROM Hareket_Tipleri
     WHERE hareket_tipi_id = NEW.hareket_tipi_id;

    v_degisim := NEW.miktar * v_yon;

    -- Önce var olan bakiye güncellenir. Tek adımlık INSERT ... ON CONFLICT kullanılamaz: eklenmek istenen
    -- satır (çıkışta eksi miktar) çakışma denetiminden önce CHECK kısıtına takılır ve stok olsa bile her çıkış reddedilir.
    UPDATE Stok_Bakiyeleri
       SET fiziksel_miktar = fiziksel_miktar + v_degisim
     WHERE varyant_id = NEW.varyant_id
       AND lokasyon_id = NEW.lokasyon_id
       AND lot_id IS NOT DISTINCT FROM NEW.lot_id;

    IF NOT FOUND THEN
        -- Bakiye satırı yoksa stok 0 sayılır: çıkışta eksi değer chk_stok_bakiyeleri_fiziksel kısıtına takılır.
        -- Aynı anda ilk girişi yapan iki işlem için ON CONFLICT ile birleştirilir.
        INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar)
        VALUES (NEW.varyant_id, NEW.lokasyon_id, NEW.lot_id, v_degisim)
        ON CONFLICT ON CONSTRAINT uq_stok_bakiyeleri_varyant_lokasyon_lot
        DO UPDATE SET fiziksel_miktar = Stok_Bakiyeleri.fiziksel_miktar + EXCLUDED.fiziksel_miktar;
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_stok_hareket_bakiye
AFTER INSERT ON Stok_Hareketleri
FOR EACH ROW
EXECUTE FUNCTION fn_stok_hareket_bakiye();
