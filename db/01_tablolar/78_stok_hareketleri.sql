-- Tablo 78: Stok_Hareketleri
-- Modül: M11 Depo işlemleri ve stok defteri | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/M11_*.md dosyasında "78 · Stok_Hareketleri" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Stok_Hareketleri (
    hareket_id BIGSERIAL PRIMARY KEY,
    hareket_tipi_id SMALLINT NOT NULL REFERENCES Hareket_Tipleri(hareket_tipi_id),
    varyant_id INT NOT NULL REFERENCES Urun_Varyantlari(varyant_id),
    lokasyon_id INT NOT NULL REFERENCES Depo_Lokasyonlari(lokasyon_id),
    lot_id INT REFERENCES Parti_Lotlar(lot_id),
    miktar NUMERIC(14,3) NOT NULL,
    birim_maliyet NUMERIC(15,4),
    irsaliye_detay_id INT REFERENCES Irsaliye_Detaylari(irsaliye_detay_id),
    transfer_detay_id INT REFERENCES Transfer_Detaylari(transfer_detay_id),
    sayim_detay_id INT REFERENCES Stok_Sayim_Detaylari(sayim_detay_id),
    kullanici_id INT NOT NULL REFERENCES Kullanicilar(kullanici_id),
    islem_tarihi TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_stok_hareketleri_miktar CHECK (miktar > 0),
    CONSTRAINT chk_stok_hareketleri_maliyet CHECK (birim_maliyet >= 0),
    CONSTRAINT chk_stok_hareketleri_kaynak CHECK (num_nonnulls(irsaliye_detay_id, transfer_detay_id, sayim_detay_id) = 1),
    CONSTRAINT fk_stok_hareketleri_lot_varyant FOREIGN KEY (lot_id, varyant_id)
        REFERENCES Parti_Lotlar(lot_id, varyant_id)
);
