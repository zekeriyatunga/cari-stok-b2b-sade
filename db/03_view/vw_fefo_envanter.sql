-- Görünüm: vw_fefo_envanter
-- Modül: M6 Depo yapısı ve envanter | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "vw_fefo_envanter"
-- Gereksinim: 13, 28, 39, 40, 41, 44 ve 47 numaralı tablolar.
--
-- Kullanılabilir miktarı sıfırdan büyük, kalite durumu ONAYLI ve SKT'si geçmemiş lotları
-- son kullanma tarihine göre artan (FEFO: First Expired, First Out) sırada döndürür.
-- Sipariş onayı rezervasyon tetikleyicisi (Zk-03) bu görünümü kullanır.

CREATE OR REPLACE VIEW vw_fefo_envanter AS
SELECT
    sb.stok_id,
    s.isletme_id,
    d.depo_id,
    d.kod AS depo_kodu,
    sb.lokasyon_id,
    l.barkod AS lokasyon_barkod,
    sb.varyant_id,
    v.sku,
    pl.lot_id,
    pl.lot_no,
    pl.son_kullanma_tarihi,
    pl.kalite_durumu,
    sb.fiziksel_miktar,
    sb.rezerve_miktar,
    sb.kullanilabilir_miktar
FROM Stok_Bakiyeleri sb
JOIN Parti_Lotlar pl ON pl.lot_id = sb.lot_id
JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sb.lokasyon_id
JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
JOIN Depolar d ON d.depo_id = b.depo_id
JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
JOIN Urun_Varyantlari v ON v.varyant_id = sb.varyant_id
WHERE sb.kullanilabilir_miktar > 0
  AND pl.kalite_durumu = 'ONAYLI'
  AND (pl.son_kullanma_tarihi IS NULL OR pl.son_kullanma_tarihi >= CURRENT_DATE)
ORDER BY pl.son_kullanma_tarihi ASC NULLS LAST, pl.lot_id ASC;
