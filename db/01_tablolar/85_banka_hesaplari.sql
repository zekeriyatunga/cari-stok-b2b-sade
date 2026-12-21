-- Tablo 85: Banka_Hesaplari
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M13_*.md dosyasında "85 · Banka_Hesaplari" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Banka_Hesaplari (
    banka_hesap_id SERIAL PRIMARY KEY,
    -- Hesap sahibi işletme, banka ve para birimi referans tablolarından gelir
    isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    banka_id SMALLINT NOT NULL REFERENCES Bankalar(banka_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    -- IBAN benzersizdir ve ülke kodu + 2 rakam + 11-30 harf/rakam biçiminde olmalıdır
    iban VARCHAR(34) NOT NULL UNIQUE,
    hesap_tipi VARCHAR(8) NOT NULL,
    CONSTRAINT chk_banka_hesaplari_iban CHECK (iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
    CONSTRAINT chk_banka_hesaplari_tip CHECK (hesap_tipi IN ('VADESIZ', 'VADELI', 'DBS', 'POS')),
    -- Bileşik FK hedefi: Odemeler, seçilen hesabın ödeyen/alan işletmeye ait olduğunu bu çiftle doğrular
    CONSTRAINT uq_banka_hesaplari_hesap_isletme UNIQUE (banka_hesap_id, isletme_id)
);
