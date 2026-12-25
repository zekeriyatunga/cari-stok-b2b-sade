-- Görünüm: vw_depo_stok
-- Modül: M6 Depo yapısı ve envanter | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "vw_depo_stok"
-- Gereksinim: 13, 22, 25, 28, 39, 40, 41 ve 47 numaralı tablolar.
--
-- Depo ve varyant bazında fiziksel, rezerve ve kullanılabilir miktar toplamlarını verir.
-- Flask stok bakiyesi listesi ekranı (Bu-15) bu görünüm üzerinden sorgular.

CREATE OR REPLACE VIEW vw_depo_stok AS
SELECT
    s.isletme_id,
    d.depo_id,
    d.kod AS depo_kodu,
    d.ad AS depo_adi,
    v.varyant_id,
    v.sku,
    u.ad AS urun_adi,
    v.varyant_adi,
    brm.kod AS birim_kodu,
    SUM(sb.fiziksel_miktar) AS fiziksel_miktar,
    SUM(sb.rezerve_miktar) AS rezerve_miktar,
    SUM(sb.kullanilabilir_miktar) AS kullanilabilir_miktar
FROM Stok_Bakiyeleri sb
JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sb.lokasyon_id
JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
JOIN Depolar d ON d.depo_id = b.depo_id
JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
JOIN Urun_Varyantlari v ON v.varyant_id = sb.varyant_id
JOIN Urunler u ON u.urun_id = v.urun_id
JOIN Birimler brm ON brm.birim_id = u.temel_birim_id
GROUP BY
    s.isletme_id,
    d.depo_id,
    d.kod,
    d.ad,
    v.varyant_id,
    v.sku,
    u.ad,
    v.varyant_adi,
    brm.kod;
