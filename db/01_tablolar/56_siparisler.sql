-- Tablo 56: Siparisler
-- Modül: M8 Sipariş ve rezervasyon | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/M08_*.md dosyasında "56 · Siparisler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Siparisler (
    siparis_id SERIAL PRIMARY KEY,
    siparis_no VARCHAR(30) NOT NULL UNIQUE,
    alici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    satici_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    teklif_id INT REFERENCES Teklifler(teklif_id),
    teslimat_adres_id INT NOT NULL,
    fatura_adres_id INT NOT NULL,
    durum_id SMALLINT NOT NULL REFERENCES Siparis_Durumlari(durum_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    kur_degeri NUMERIC(12,4) NOT NULL DEFAULT 1,
    siparis_tarihi TIMESTAMPTZ NOT NULL DEFAULT now(),
    genel_toplam NUMERIC(15,2) NOT NULL DEFAULT 0,  -- bilinçli istisna (a): tetikleyici hesaplar
    olusturan_id INT NOT NULL REFERENCES Kullanicilar(kullanici_id),
    CONSTRAINT chk_siparisler_kur CHECK (kur_degeri > 0),
    CONSTRAINT chk_siparisler_alici_satici CHECK (alici_isletme_id <> satici_isletme_id),
    -- Teslimat ve fatura adresi, siparişi veren alıcı firmaya ait olmak zorunda
    CONSTRAINT fk_siparisler_teslimat_adres FOREIGN KEY (teslimat_adres_id, alici_isletme_id)
        REFERENCES Adresler(adres_id, isletme_id),
    CONSTRAINT fk_siparisler_fatura_adres FOREIGN KEY (fatura_adres_id, alici_isletme_id)
        REFERENCES Adresler(adres_id, isletme_id)
);
