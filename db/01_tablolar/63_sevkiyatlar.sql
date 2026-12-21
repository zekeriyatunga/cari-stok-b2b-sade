-- Tablo 63: Sevkiyatlar
-- Modül: M9 Lojistik ve irsaliye | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/M09_*.md dosyasında "63 · Sevkiyatlar" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Sevkiyatlar (
    sevkiyat_id SERIAL PRIMARY KEY,
    tasiyici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    -- Araç ve şoför ayrı tablo tutulmaz; sevkiyat anındaki plaka ve şoför adı yazılır
    plaka VARCHAR(12),
    sofor_ad_soyad VARCHAR(120),
    takip_no VARCHAR(50),
    cikis_tarihi TIMESTAMPTZ,
    teslim_tarihi TIMESTAMPTZ,
    teslim_alan VARCHAR(100),
    navlun_tutari NUMERIC(12,2) NOT NULL DEFAULT 0,
    durum VARCHAR(10) NOT NULL,
    CONSTRAINT chk_sevkiyatlar_navlun CHECK (navlun_tutari >= 0),
    CONSTRAINT chk_sevkiyatlar_durum CHECK (durum IN ('PLANLANDI', 'YOLDA', 'TESLIM', 'IPTAL')),
    CONSTRAINT chk_sevkiyatlar_tarih CHECK (teslim_tarihi IS NULL OR teslim_tarihi >= cikis_tarihi)
);
