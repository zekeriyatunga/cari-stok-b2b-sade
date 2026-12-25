-- Tablo 90: Odeme_Kapatmalari
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M13_*.md dosyasında "90 · Odeme_Kapatmalari" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

-- =====================================================================
-- Modül   : M13 Finans ve Cari (Tablo 90)
-- Dosya   : 90_odeme_kapatmalari.sql
-- Açıklama: Bir ödemenin hangi faturaları ne kadar kapattığını tutan
--           çoka-çok ilişki (kapatma/eşleştirme) tablosu.
-- =====================================================================

CREATE TABLE Odeme_Kapatmalari (
    -- Kapatmada kullanılan ödeme kaydı.
    odeme_id  INT NOT NULL,

    -- Kapatılan fatura kaydı.
    fatura_id INT NOT NULL,

    -- Bu ödemeden bu faturaya ayrılan kapatma tutarı (sıfırdan büyük olmalı).
    tutar     NUMERIC(15,2) NOT NULL
        CONSTRAINT chk_odeme_kapatmalari_tutar CHECK (tutar > 0),

    -- Aynı ödeme aynı faturaya birden fazla satırda bağlanamasın diye bileşik PK.
    CONSTRAINT pk_odeme_kapatmalari
        PRIMARY KEY (odeme_id, fatura_id),

    CONSTRAINT fk_odeme_kapatmalari_odeme
        FOREIGN KEY (odeme_id) REFERENCES Odemeler(odeme_id) ON DELETE RESTRICT,

    CONSTRAINT fk_odeme_kapatmalari_fatura
        FOREIGN KEY (fatura_id) REFERENCES Faturalar(fatura_id) ON DELETE RESTRICT
);  