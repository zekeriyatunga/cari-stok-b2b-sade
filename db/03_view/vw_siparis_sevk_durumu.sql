-- Görünüm: vw_siparis_sevk_durumu
-- Modül: M8 Sipariş ve rezervasyon | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "vw_siparis_sevk_durumu"
-- Gereksinim: 25, 28, 56, 57, 64, 65 numaralı tablolar ve fn_birim_cevir.
--
-- Sipariş kalemi bazında sipariş edilen, sevk edilen ve kalan miktar. Sevk edilen ve kalan miktar tabloda
-- tutulmaz (3NF); kalemin irsaliyelerinden hesaplanır. Sipariş ve irsaliye farklı birimle yazılmış olabileceği
-- için hepsi ürünün temel biriminde verilir. İptal edilmiş irsaliyeler ve iade irsaliyeleri sevk sayılmaz.
-- Fazla sevkte kalan sıfır gösterilir; fazlası fazla_sevk sütununda görünür.

CREATE OR REPLACE VIEW vw_siparis_sevk_durumu AS
WITH sevk AS (
    SELECT d.siparis_detay_id,
           SUM(fn_birim_cevir(v.urun_id, d.birim_id, d.miktar)) AS sevk_edilen
      FROM Irsaliye_Detaylari d
      JOIN Irsaliyeler i ON i.irsaliye_id = d.irsaliye_id
      JOIN Urun_Varyantlari v ON v.varyant_id = d.varyant_id
     WHERE i.irsaliye_tipi = 'SEVK'
       AND i.durum <> 'IPTAL'
       AND d.siparis_detay_id IS NOT NULL
     GROUP BY d.siparis_detay_id
)
SELECT s.siparis_id,
       s.siparis_no,
       s.alici_isletme_id,
       s.satici_isletme_id,
       sd.siparis_detay_id,
       sd.varyant_id,
       v.sku,
       u.temel_birim_id,
       fn_birim_cevir(v.urun_id, sd.birim_id, sd.miktar) AS siparis_miktari,
       COALESCE(sv.sevk_edilen, 0) AS sevk_edilen_miktar,
       GREATEST(fn_birim_cevir(v.urun_id, sd.birim_id, sd.miktar) - COALESCE(sv.sevk_edilen, 0), 0) AS kalan_miktar,
       GREATEST(COALESCE(sv.sevk_edilen, 0) - fn_birim_cevir(v.urun_id, sd.birim_id, sd.miktar), 0) AS fazla_sevk
  FROM Siparis_Detaylari sd
  JOIN Siparisler s ON s.siparis_id = sd.siparis_id
  JOIN Urun_Varyantlari v ON v.varyant_id = sd.varyant_id
  JOIN Urunler u ON u.urun_id = v.urun_id
  LEFT JOIN sevk sv ON sv.siparis_detay_id = sd.siparis_detay_id;
