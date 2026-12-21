-- Tablo 87: Cek_Senetler
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M13_*.md dosyasında "87 · Cek_Senetler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

CREATE TABLE Cek_Senetler (
    cek_senet_id SERIAL PRIMARY KEY,
    evrak_tipi VARCHAR(5) NOT NULL,
    portfoy_no VARCHAR(30) NOT NULL UNIQUE,
    seri_no VARCHAR(40) NOT NULL,
    -- Banka senette boş olabilir, çekte zorunludur (aşağıdaki ikinci CHECK)
    banka_id SMALLINT REFERENCES Bankalar(banka_id),
    kesideci_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    -- Evrakı elinde tutan (alacaklı) işletme
    alacakli_isletme_id INT NOT NULL REFERENCES Isletmeler(isletme_id),
    para_birimi_id SMALLINT NOT NULL REFERENCES Para_Birimleri(para_birimi_id),
    tutar NUMERIC(15,2) NOT NULL,
    duzenleme_tarihi DATE NOT NULL,
    vade_tarihi DATE NOT NULL,
    durum VARCHAR(12) NOT NULL DEFAULT 'PORTFOYDE',
    CONSTRAINT chk_cek_senetler_tip CHECK (evrak_tipi IN ('CEK', 'SENET')),
    CONSTRAINT chk_cek_senetler_tutar CHECK (tutar > 0),
    -- Vade, düzenleme tarihinden önce olamaz
    CONSTRAINT chk_cek_senetler_vade CHECK (vade_tarihi >= duzenleme_tarihi),
    -- Evrak çek değilse banka boş olabilir; çek ise banka dolu olmak zorundadır
    CONSTRAINT chk_cek_senetler_cek_banka CHECK (evrak_tipi <> 'CEK' OR banka_id IS NOT NULL),
    CONSTRAINT chk_cek_senetler_durum CHECK (durum IN ('PORTFOYDE', 'TAHSILDE', 'ODENDI', 'KARSILIKSIZ', 'IADE')),
    -- Keşideci kendi evrakının alacaklısı olamaz
    CONSTRAINT chk_cek_senetler_taraflar CHECK (alacakli_isletme_id <> kesideci_isletme_id)
);
