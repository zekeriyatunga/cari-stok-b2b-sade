-- Tetikleyici: trg_fiyat_gecmisi
-- Modül: M4 Ürün kataloğu | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_fiyat_gecmisi"
-- Gereksinim: 28 ve 32 numaralı tablolar.
--
-- Urun_Varyantlari AFTER UPDATE OF liste_fiyati: fiyat gerçekten değiştiyse eski ve yeni değeri
-- Urun_Fiyat_Gecmisi'ne yazar. Değiştiren kullanıcı, Flask'ın her istekte ayarlayacağı
-- app.kullanici_id oturum değişkeninden alınır; ayarlı değilse boş kalır.

CREATE OR REPLACE FUNCTION fn_fiyat_gecmisi()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Urun_Fiyat_Gecmisi'ne yazma yetkisi yok (db/05_yetkiler); kaydı fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF NEW.liste_fiyati IS DISTINCT FROM OLD.liste_fiyati THEN
        INSERT INTO Urun_Fiyat_Gecmisi (varyant_id, eski_fiyat, yeni_fiyat, degistiren_id)
        VALUES (NEW.varyant_id, OLD.liste_fiyati, NEW.liste_fiyati,
                NULLIF(current_setting('app.kullanici_id', true), '')::INT);
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_fiyat_gecmisi
AFTER UPDATE OF liste_fiyati ON Urun_Varyantlari
FOR EACH ROW
EXECUTE FUNCTION fn_fiyat_gecmisi();
