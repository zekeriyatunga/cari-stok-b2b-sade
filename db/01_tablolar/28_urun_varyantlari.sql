-- Tablo 28: Urun_Varyantlari
-- Modül: M4 Ürün kataloğu | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/M04_*.md dosyasında "28 · Urun_Varyantlari" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Urun_Varyantlari (
    varyant_id SERIAL PRIMARY KEY,
    urun_id INT NOT NULL REFERENCES Urunler(urun_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    sku VARCHAR(50) NOT NULL UNIQUE,
    gtin VARCHAR(14) UNIQUE,
    varyant_adi VARCHAR(150) NOT NULL,
    liste_fiyati NUMERIC(15,2) NOT NULL,
    aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_urun_varyantlari_fiyat CHECK (liste_fiyati >= 0),
    CONSTRAINT uq_urun_varyantlari_urun_ad UNIQUE (urun_id, varyant_adi)
);
