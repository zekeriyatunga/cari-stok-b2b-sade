-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-12)
-- Dosya   : vw_cari_risk_durumu.sql
-- Açıklama: Tanımlı risk limitleri ile güncel cari bakiyeyi karşılaştırıp
--           kalan limiti ve aşım durumunu gösterir.
-- =====================================================================

CREATE OR REPLACE VIEW vw_cari_risk_durumu AS
SELECT
    rl.risk_id,
    rl.alacakli_isletme_id,
    rl.borclu_isletme_id,
    rl.para_birimi_id,
    rl.acik_hesap_limiti,
    rl.cek_senet_limiti,
    rl.toplam_limit,
    rl.siparis_engelle_mi,
    COALESCE(cb.bakiye, 0.00)                       AS mevcut_bakiye,
    rl.toplam_limit - COALESCE(cb.bakiye, 0.00)     AS kalan_limit,
    (COALESCE(cb.bakiye, 0.00) > rl.toplam_limit)   AS limit_asildi_mi
FROM Cari_Risk_Limitleri rl
LEFT JOIN vw_cari_bakiye cb
       ON cb.alacakli_isletme_id = rl.alacakli_isletme_id
      AND cb.borclu_isletme_id   = rl.borclu_isletme_id
      AND cb.para_birimi_id      = rl.para_birimi_id;