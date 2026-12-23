-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-12)
-- Dosya   : vw_cari_bakiye.sql
-- Açıklama: Satıcı (alacaklı) - alıcı (borçlu) - para birimi bazında
--           toplam borç, toplam alacak ve net cari bakiye görünümü.
-- =====================================================================

CREATE OR REPLACE VIEW vw_cari_bakiye AS
SELECT
    ch.alacakli_isletme_id,
    ch.borclu_isletme_id,
    ch.para_birimi_id,
    SUM(ch.borc_tutari)                    AS toplam_borc,
    SUM(ch.alacak_tutari)                  AS toplam_alacak,
    SUM(ch.borc_tutari - ch.alacak_tutari) AS bakiye
FROM Cari_Hareketler ch
GROUP BY
    ch.alacakli_isletme_id,
    ch.borclu_isletme_id,
    ch.para_birimi_id;