-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-13 / Yoldaş revizyonu)
-- Dosya   : vw_cek_senet_portfoy.sql
-- Açıklama: PORTFOYDE ve TAHSILDE durumundaki çek ve senetlerin alacaklı
--           işletme, evrak tipi, para birimi ve durum bazında portföy özetini gösterir.
-- =====================================================================

CREATE OR REPLACE VIEW vw_cek_senet_portfoy AS
SELECT
    cs.alacakli_isletme_id,
    cs.evrak_tipi,
    cs.para_birimi_id,
    cs.durum,
    COUNT(*)            AS evrak_adedi,
    SUM(cs.tutar)       AS toplam_tutar,
    MIN(cs.vade_tarihi) AS en_yakin_vade,
    MAX(cs.vade_tarihi) AS en_uzak_vade
FROM Cek_Senetler cs
WHERE cs.durum IN ('PORTFOYDE', 'TAHSILDE')
GROUP BY
    cs.alacakli_isletme_id,
    cs.evrak_tipi,
    cs.para_birimi_id,
    cs.durum;
