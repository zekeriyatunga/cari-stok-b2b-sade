-- Tablo 51: Teklifler
-- Modül: M7 Teklif | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/M07_*.md dosyasında "51 · Teklifler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Teklifler (
    teklif_id SERIAL PRIMARY KEY,
    alici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    satici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    teklif_no VARCHAR(30) NOT NULL,
    revizyon_no SMALLINT NOT NULL DEFAULT 1,
    kur_degeri NUMERIC(12,4) NOT NULL DEFAULT 1,
    gecerlilik_bitis DATE NOT NULL,
    odeme_vadesi_gun SMALLINT NOT NULL DEFAULT 0,
    genel_toplam NUMERIC(15,2) NOT NULL DEFAULT 0,  -- bilinçli istisna (a): tetikleyici hesaplar
    durum VARCHAR(10) NOT NULL,
    CONSTRAINT chk_teklifler_kur CHECK (kur_degeri > 0),
    CONSTRAINT chk_teklifler_vade CHECK (odeme_vadesi_gun >= 0),
    CONSTRAINT chk_teklifler_durum CHECK (durum IN ('TASLAK', 'GONDERILDI', 'KABUL', 'RED', 'SIPARIS')),
    -- Aynı teklif numarasının her revizyonu ayrı satırdır
    CONSTRAINT uq_teklifler_no_revizyon UNIQUE (teklif_no, revizyon_no),
    CONSTRAINT chk_teklifler_alici_satici CHECK (alici_isletme_id <> satici_isletme_id)
);
