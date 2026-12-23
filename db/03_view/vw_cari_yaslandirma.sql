-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-13)
-- Dosya   : vw_cari_yaslandirma.sql
-- Açıklama: Cari_Hareketler üzerinden vade dilimlerine göre yaşlandırma
--           (vadesi gelmemiş, 1-30, 31-60, 61-90 ve 90+ gün gecikmiş).
-- =====================================================================

CREATE OR REPLACE VIEW vw_cari_yaslandirma AS
SELECT
    ch.alacakli_isletme_id,
    ch.borclu_isletme_id,
    ch.para_birimi_id,
    COALESCE(SUM(CASE
        WHEN ch.vade_tarihi IS NULL OR ch.vade_tarihi >= CURRENT_DATE
        THEN (ch.borc_tutari - ch.alacak_tutari) ELSE 0
    END), 0.00) AS vadesi_gelmemis,
    COALESCE(SUM(CASE
        WHEN ch.vade_tarihi < CURRENT_DATE
         AND (CURRENT_DATE - ch.vade_tarihi) BETWEEN 1 AND 30
        THEN (ch.borc_tutari - ch.alacak_tutari) ELSE 0
    END), 0.00) AS gecikme_1_30_gun,
    COALESCE(SUM(CASE
        WHEN ch.vade_tarihi < CURRENT_DATE
         AND (CURRENT_DATE - ch.vade_tarihi) BETWEEN 31 AND 60
        THEN (ch.borc_tutari - ch.alacak_tutari) ELSE 0
    END), 0.00) AS gecikme_31_60_gun,
    COALESCE(SUM(CASE
        WHEN ch.vade_tarihi < CURRENT_DATE
         AND (CURRENT_DATE - ch.vade_tarihi) BETWEEN 61 AND 90
        THEN (ch.borc_tutari - ch.alacak_tutari) ELSE 0
    END), 0.00) AS gecikme_61_90_gun,
    COALESCE(SUM(CASE
        WHEN ch.vade_tarihi < CURRENT_DATE
         AND (CURRENT_DATE - ch.vade_tarihi) > 90
        THEN (ch.borc_tutari - ch.alacak_tutari) ELSE 0
    END), 0.00) AS gecikme_90_ustu,
    COALESCE(SUM(ch.borc_tutari - ch.alacak_tutari), 0.00) AS toplam_bakiye
FROM Cari_Hareketler ch
GROUP BY
    ch.alacakli_isletme_id,
    ch.borclu_isletme_id,
    ch.para_birimi_id;