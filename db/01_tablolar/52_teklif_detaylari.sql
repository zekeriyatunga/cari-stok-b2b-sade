-- Tablo 52: Teklif_Detaylari
-- Modül: M7 Teklif | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/M07_*.md dosyasında "52 · Teklif_Detaylari" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Teklif_Detaylari (
    teklif_detay_id SERIAL PRIMARY KEY,
    teklif_id INT NOT NULL REFERENCES Teklifler(teklif_id),
    varyant_id INT NOT NULL REFERENCES Urun_Varyantlari(varyant_id),
    birim_id SMALLINT NOT NULL REFERENCES Birimler(birim_id),
    miktar NUMERIC(14,3) NOT NULL,
    birim_fiyat NUMERIC(15,2) NOT NULL,
    iskonto_orani NUMERIC(5,2) NOT NULL DEFAULT 0,
    kdv_orani NUMERIC(5,2) NOT NULL,  -- teklif anındaki oran (anlık görüntü)
    teslim_suresi_gun SMALLINT,
    CONSTRAINT chk_teklif_detaylari_miktar CHECK (miktar > 0),
    CONSTRAINT chk_teklif_detaylari_fiyat CHECK (birim_fiyat >= 0),
    CONSTRAINT chk_teklif_detaylari_iskonto CHECK (iskonto_orani >= 0 AND iskonto_orani <= 100),
    CONSTRAINT chk_teklif_detaylari_teslim CHECK (teslim_suresi_gun >= 0)
);
