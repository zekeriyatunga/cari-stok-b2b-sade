-- Tablo 20: Kategoriler
-- Modül: M4 Ürün kataloğu | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/M04_*.md dosyasında "20 · Kategoriler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Kategoriler (
    kategori_id SERIAL PRIMARY KEY,
    ust_kategori_id INT REFERENCES Kategoriler(kategori_id),
    kod VARCHAR(20) NOT NULL UNIQUE,
    ad VARCHAR(100) NOT NULL,
    lot_zorunlu_mu BOOLEAN NOT NULL DEFAULT FALSE,
    skt_zorunlu_mu BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_kategoriler_kendi_ustu CHECK (ust_kategori_id <> kategori_id)
);
