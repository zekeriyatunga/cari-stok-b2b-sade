-- Tablo 36: Musteri_Ozel_Fiyatlar
-- Modül: M5 Fiyat | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/M05_*.md dosyasında "36 · Musteri_Ozel_Fiyatlar" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Musteri_Ozel_Fiyatlar (
    ozel_fiyat_id SERIAL PRIMARY KEY,
    satici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    alici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    varyant_id INT NOT NULL REFERENCES Urun_Varyantlari(varyant_id),
    birim_id SMALLINT NOT NULL REFERENCES Birimler(birim_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    ozel_fiyat NUMERIC(15,2) NOT NULL,
    baslangic DATE NOT NULL,
    bitis DATE,
    CONSTRAINT chk_musteri_ozel_fiyatlar_fiyat CHECK (ozel_fiyat > 0),
    CONSTRAINT chk_musteri_ozel_fiyatlar_satici_alici CHECK (satici_isletme_id <> alici_isletme_id),
    CONSTRAINT ex_musteri_ozel_fiyatlar_cakisma EXCLUDE USING gist (satici_isletme_id WITH =, alici_isletme_id WITH =, varyant_id WITH =, birim_id WITH =, daterange(baslangic, bitis, '[]') WITH &&)
);
