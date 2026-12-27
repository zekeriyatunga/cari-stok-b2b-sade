-- =====================================================================
-- Modül   : M12/M13 Fatura ve Finans (Em-13 / Yoldaş revizyonu)
-- Dosya   : vw_fatura_odeme_durumu.sql
-- Açıklama: Her faturanın toplamını, onaylı ödemelerle kapatılan tutarını,
--           kalan tutarını ve ödeme durumunu (KAPALI / KISMI / GECIKTI / ACIK / IPTAL) gösterir.
-- =====================================================================

CREATE OR REPLACE VIEW vw_fatura_odeme_durumu AS
SELECT
    f.fatura_id,
    f.fatura_no,
    f.fatura_tipi,
    f.duzenleyen_isletme_id,
    f.alici_isletme_id,
    f.para_birimi_id,
    f.kesim_tarihi,
    f.vade_tarihi,
    f.durum AS fatura_durumu,
    f.genel_toplam,
    COALESCE(SUM(CASE WHEN o.durum = 'ONAYLANDI' THEN ok.tutar ELSE 0 END), 0.00) AS odenen_tutar,
    f.genel_toplam
        - COALESCE(SUM(CASE WHEN o.durum = 'ONAYLANDI' THEN ok.tutar ELSE 0 END), 0.00) AS kalan_tutar,
    CASE
        WHEN f.durum = 'IPTAL' THEN 'IPTAL'
        WHEN COALESCE(SUM(CASE WHEN o.durum = 'ONAYLANDI' THEN ok.tutar ELSE 0 END), 0.00) >= f.genel_toplam
             AND f.genel_toplam > 0 THEN 'KAPALI'
        WHEN f.vade_tarihi < CURRENT_DATE
             AND (f.genel_toplam - COALESCE(SUM(CASE WHEN o.durum = 'ONAYLANDI' THEN ok.tutar ELSE 0 END), 0.00)) > 0 THEN 'GECIKTI'
        WHEN COALESCE(SUM(CASE WHEN o.durum = 'ONAYLANDI' THEN ok.tutar ELSE 0 END), 0.00) > 0 THEN 'KISMI'
        ELSE 'ACIK'
    END AS odeme_durumu
FROM Faturalar f
LEFT JOIN Odeme_Kapatmalari ok ON ok.fatura_id = f.fatura_id
LEFT JOIN Odemeler o           ON o.odeme_id   = ok.odeme_id
GROUP BY
    f.fatura_id,
    f.fatura_no,
    f.fatura_tipi,
    f.duzenleyen_isletme_id,
    f.alici_isletme_id,
    f.para_birimi_id,
    f.kesim_tarihi,
    f.vade_tarihi,
    f.durum,
    f.genel_toplam;
