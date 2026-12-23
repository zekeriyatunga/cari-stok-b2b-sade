-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-13)
-- Dosya   : vw_kasa_banka_bakiye.sql
-- Açıklama: Onaylı ödemeler üzerinden her kasa ve banka hesabının
--           toplam giriş, toplam çıkış ve güncel bakiyesini gösterir.
-- =====================================================================

CREATE OR REPLACE VIEW vw_kasa_banka_bakiye AS
SELECT
    'KASA'::VARCHAR(10) AS hesap_kaynagi,
    k.kasa_id           AS hesap_id,
    k.kod || ' - ' || k.ad AS hesap_tanimi,
    k.para_birimi_id,
    COALESCE(SUM(CASE WHEN o.alan_kasa_id = k.kasa_id THEN o.tutar ELSE 0 END), 0.00)   AS toplam_giris,
    COALESCE(SUM(CASE WHEN o.odeyen_kasa_id = k.kasa_id THEN o.tutar ELSE 0 END), 0.00) AS toplam_cikis,
    COALESCE(SUM(
        CASE
            WHEN o.alan_kasa_id = k.kasa_id   THEN  o.tutar
            WHEN o.odeyen_kasa_id = k.kasa_id THEN -o.tutar
            ELSE 0
        END
    ), 0.00) AS bakiye
FROM Kasalar k
LEFT JOIN Odemeler o
       ON o.durum = 'ONAYLANDI'
      AND (o.alan_kasa_id = k.kasa_id OR o.odeyen_kasa_id = k.kasa_id)
GROUP BY k.kasa_id, k.kod, k.ad, k.para_birimi_id

UNION ALL

SELECT
    'BANKA'::VARCHAR(10) AS hesap_kaynagi,
    b.banka_hesap_id     AS hesap_id,
    b.iban               AS hesap_tanimi,
    b.para_birimi_id,
    COALESCE(SUM(CASE WHEN o.alan_banka_hesap_id = b.banka_hesap_id THEN o.tutar ELSE 0 END), 0.00)   AS toplam_giris,
    COALESCE(SUM(CASE WHEN o.odeyen_banka_hesap_id = b.banka_hesap_id THEN o.tutar ELSE 0 END), 0.00) AS toplam_cikis,
    COALESCE(SUM(
        CASE
            WHEN o.alan_banka_hesap_id = b.banka_hesap_id   THEN  o.tutar
            WHEN o.odeyen_banka_hesap_id = b.banka_hesap_id THEN -o.tutar
            ELSE 0
        END
    ), 0.00) AS bakiye
FROM Banka_Hesaplari b
LEFT JOIN Odemeler o
       ON o.durum = 'ONAYLANDI'
      AND (o.alan_banka_hesap_id = b.banka_hesap_id OR o.odeyen_banka_hesap_id = b.banka_hesap_id)
GROUP BY b.banka_hesap_id, b.iban, b.para_birimi_id;