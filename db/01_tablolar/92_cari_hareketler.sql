-- Tablo 92: Cari_Hareketler
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/M13_*.md dosyasında "92 · Cari_Hareketler" başlığı
-- Not: Sadece CREATE TABLE ve kısıtları yaz. Örnek veri db/02_ornek_veri/, denemeler db/testler/ altına gider.

-- =====================================================================
-- Modül   : M13 Finans ve Cari (Tablo 92)
-- Dosya   : 92_cari_hareketler.sql
-- Açıklama: Değiştirilemez cari defter. Satıcı (alacaklı) - alıcı (borçlu)
--           çifti için borç veya alacak satırı tutar.
-- =====================================================================

CREATE TABLE Cari_Hareketler (
    cari_hareket_id     BIGSERIAL PRIMARY KEY,

    -- Alacaklı (satıcı) ve borçlu (alıcı) işletmeler zorunludur.
    alacakli_isletme_id INT NOT NULL,
    borclu_isletme_id   INT NOT NULL,

    -- Açılış devri satırlarında ikisi de boş olabilir; belge kaynaklıysa biri dolar.
    fatura_id           INT,
    odeme_id            INT,

    -- İptal durumunda açılan ters kayıtları ayırt eder.
    ters_kayit_mi       BOOLEAN NOT NULL DEFAULT FALSE,

    para_birimi_id      SMALLINT NOT NULL,

    -- Borç ve alacak tutarları negatif olamaz.
    borc_tutari         NUMERIC(15,2) NOT NULL DEFAULT 0
        CONSTRAINT chk_cari_hareketler_borc_tutari CHECK (borc_tutari >= 0),
    alacak_tutari       NUMERIC(15,2) NOT NULL DEFAULT 0
        CONSTRAINT chk_cari_hareketler_alacak_tutari CHECK (alacak_tutari >= 0),

    -- Kur değeri sıfırdan büyük olmalıdır.
    kur_degeri          NUMERIC(12,4) NOT NULL DEFAULT 1
        CONSTRAINT chk_cari_hareketler_kur_degeri CHECK (kur_degeri > 0),

    vade_tarihi         DATE,
    islem_tarihi        TIMESTAMPTZ NOT NULL DEFAULT now(),

    -- İşletmeler silinirse cari geçmiş kaybolmasın diye silme engellenir.
    CONSTRAINT fk_cari_hareketler_alacakli
        FOREIGN KEY (alacakli_isletme_id) REFERENCES Isletmeler(isletme_id) ON DELETE RESTRICT,
    CONSTRAINT fk_cari_hareketler_borclu
        FOREIGN KEY (borclu_isletme_id) REFERENCES Isletmeler(isletme_id) ON DELETE RESTRICT,
    CONSTRAINT fk_cari_hareketler_fatura
        FOREIGN KEY (fatura_id) REFERENCES Faturalar(fatura_id) ON DELETE RESTRICT,
    CONSTRAINT fk_cari_hareketler_odeme
        FOREIGN KEY (odeme_id) REFERENCES Odemeler(odeme_id) ON DELETE RESTRICT,
    CONSTRAINT fk_cari_hareketler_para_birimi
        FOREIGN KEY (para_birimi_id) REFERENCES Para_Birimleri(para_birimi_id) ON DELETE RESTRICT,

    -- Bir işletme kendisiyle cari hareket oluşturamaz.
    CONSTRAINT chk_cari_hareketler_taraflar_farkli
        CHECK (alacakli_isletme_id <> borclu_isletme_id),

    -- Satır ya yalnızca borç ya da yalnızca alacak taşımalıdır.
    CONSTRAINT chk_cari_hareketler_borc_veya_alacak
        CHECK ((borc_tutari > 0) <> (alacak_tutari > 0)),

    -- En fazla bir belgeye (fatura veya ödeme) bağlanabilir; ikisi de boşsa açılış devridir.
    CONSTRAINT chk_cari_hareketler_tek_belge
        CHECK (num_nonnulls(fatura_id, odeme_id) <= 1),

    -- Bir fatura cariye en fazla bir kez yazılır; iptalde en fazla bir ters kayıt açılır.
    CONSTRAINT uq_cari_hareketler_fatura_ters
        UNIQUE (fatura_id, ters_kayit_mi),

    -- Bir ödeme cariye en fazla bir kez yazılır; iptalde en fazla bir ters kayıt açılır.
    CONSTRAINT uq_cari_hareketler_odeme_ters
        UNIQUE (odeme_id, ters_kayit_mi)
);