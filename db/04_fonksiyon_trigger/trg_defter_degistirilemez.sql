-- Tetikleyici: trg_defter_degistirilemez
-- Modül: M11 Depo işlemleri ve stok defteri | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_defter_degistirilemez"
-- Gereksinim: 78 ve 92 numaralı tablolar (Cari_Hareketler bağlantısı Zk-08).
--
-- Defter tablolarında UPDATE ve DELETE işlemlerini koşulsuz reddeder.
-- Hatalı bir hareket silinmez veya değiştirilmez; ters kayıt ile düzeltilir.
-- Fonksiyon tek bir tabloya bağlı olmamak için TG_TABLE_NAME kullanır.

CREATE OR REPLACE FUNCTION fn_defter_degistirilemez()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION '% tablosunda % işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.',
        TG_TABLE_NAME, TG_OP;
END;
$$;

CREATE TRIGGER trg_defter_degistirilemez
BEFORE UPDATE OR DELETE ON Stok_Hareketleri
FOR EACH ROW
EXECUTE FUNCTION fn_defter_degistirilemez();

-- Zk-08: aynı kural cari defterine de bağlanır. Fonksiyon tablo adını TG_TABLE_NAME'den aldığı için ikinci tablo için
-- yeni fonksiyon gerekmez. Fatura/ödeme iptali trg_fatura_onay_cari / trg_odeme_cari ile ters kayıt olarak yazılır.
CREATE TRIGGER trg_defter_degistirilemez
BEFORE UPDATE OR DELETE ON Cari_Hareketler
FOR EACH ROW
EXECUTE FUNCTION fn_defter_degistirilemez();
