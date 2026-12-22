-- Tablo 80: Fatura_Detaylari
-- Modül: M12 Fatura ve iade | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M12_*.md dosyasında "80 · Fatura_Detaylari" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

-- =====================================================================
-- Modül   : M12 Fatura (Tablo 80)
-- Dosya   : 80_fatura_detaylari.sql
-- Açıklama: Fatura kalemleri. Mal satırı irsaliye kalemine bağlanır,
--           fiyat farkı / hizmet satırı ise açıklama ile girilir.
-- =====================================================================

CREATE TABLE Fatura_Detaylari (
    fatura_detay_id   SERIAL PRIMARY KEY,

    -- Her kalem mutlaka bir fatura başlığına bağlı olmalıdır.
    fatura_id         INT NOT NULL,

    -- Mal satırlarında ilgili irsaliye kalemine referans verir; hizmet satırında boş kalır.
    irsaliye_detay_id INT,

    -- Fiyat farkı veya hizmet satırlarında kullanılır; mal satırında boş kalır.
    aciklama          VARCHAR(200),

    -- Miktar sıfırdan büyük olmalıdır.
    miktar            NUMERIC(14,3) NOT NULL
        CONSTRAINT chk_fatura_detaylari_miktar CHECK (miktar > 0),

    -- Birim fiyat negatif olamaz.
    birim_fiyat       NUMERIC(15,2) NOT NULL
        CONSTRAINT chk_fatura_detaylari_birim_fiyat CHECK (birim_fiyat >= 0),

    -- İskonto oranı yüzde 0 ile 100 arasında olmalıdır.
    iskonto_orani     NUMERIC(5,2) NOT NULL DEFAULT 0
        CONSTRAINT chk_fatura_detaylari_iskonto_orani CHECK (iskonto_orani BETWEEN 0 AND 100),

    kdv_orani         NUMERIC(5,2) NOT NULL,

    -- Tevkifat oranı yüzde 0 ile 100 arasında olmalıdır.
    tevkifat_orani    NUMERIC(5,2) NOT NULL DEFAULT 0
        CONSTRAINT chk_fatura_detaylari_tevkifat_orani CHECK (tevkifat_orani BETWEEN 0 AND 100),

    -- Fatura başlığı silinirse kalemler sahipsiz kalmasın diye silme engellenir.
    CONSTRAINT fk_fatura_detaylari_fatura
        FOREIGN KEY (fatura_id) REFERENCES Faturalar(fatura_id) ON DELETE RESTRICT,

    -- İrsaliye kalemi faturalandıysa silinemez.
    CONSTRAINT fk_fatura_detaylari_irsaliye_detay
        FOREIGN KEY (irsaliye_detay_id) REFERENCES Irsaliye_Detaylari(irsaliye_detay_id) ON DELETE RESTRICT,

    -- Satır ya irsaliye kalemine bağlanır ya da açıklama taşır; ikisi birden dolu veya boş olamaz.
    CONSTRAINT chk_fatura_detaylari_kaynak_tek
        CHECK (num_nonnulls(irsaliye_detay_id, aciklama) = 1)
);