-- Tablo 88: Odemeler
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M13_*.md dosyasında "88 · Odemeler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Odemeler (
    odeme_id SERIAL PRIMARY KEY,
    odeme_no VARCHAR(30) NOT NULL UNIQUE,
    odeyen_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    alan_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    yontem_id SMALLINT NOT NULL REFERENCES Odeme_Yontemleri(yontem_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    -- TRY dışı ödemelerde kur; TRY için varsayılan 1
    kur_degeri NUMERIC(12,4) NOT NULL DEFAULT 1,
    tutar NUMERIC(15,2) NOT NULL,
    odeme_tarihi DATE NOT NULL,
    dekont_no VARCHAR(50),
    -- Çek/senetle yapılan ödemenin evrakı; bir evrak tek ödemede kullanılır. Yöntemle uyumunu trg_odeme_kontrol denetler
    cek_senet_id INT UNIQUE REFERENCES Cek_Senetler(cek_senet_id),
    -- Paranın çıktığı ve girdiği kasa ya da banka hesabı (her taraf için en fazla biri)
    odeyen_kasa_id INT REFERENCES Kasalar(kasa_id),
    odeyen_banka_hesap_id INT,
    alan_kasa_id INT REFERENCES Kasalar(kasa_id),
    alan_banka_hesap_id INT,
    durum VARCHAR(10) NOT NULL DEFAULT 'ONAYLANDI',
    CONSTRAINT chk_odemeler_kur CHECK (kur_degeri > 0),
    CONSTRAINT chk_odemeler_tutar CHECK (tutar > 0),
    CONSTRAINT chk_odemeler_durum CHECK (durum IN ('ONAYLANDI', 'IPTAL')),
    -- Bir firma kendine ödeme yapamaz
    CONSTRAINT chk_odemeler_taraflar CHECK (odeyen_isletme_id <> alan_isletme_id),
    CONSTRAINT chk_odemeler_odeyen_kaynak CHECK (num_nonnulls(odeyen_kasa_id, odeyen_banka_hesap_id) <= 1),
    CONSTRAINT chk_odemeler_alan_kaynak CHECK (num_nonnulls(alan_kasa_id, alan_banka_hesap_id) <= 1),
    -- Banka hesabı, ödemenin ilgili tarafına ait olmak zorunda
    CONSTRAINT fk_odemeler_odeyen_banka FOREIGN KEY (odeyen_banka_hesap_id, odeyen_isletme_id)
        REFERENCES Banka_Hesaplari(banka_hesap_id, isletme_id),
    CONSTRAINT fk_odemeler_alan_banka FOREIGN KEY (alan_banka_hesap_id, alan_isletme_id)
        REFERENCES Banka_Hesaplari(banka_hesap_id, isletme_id)
);
