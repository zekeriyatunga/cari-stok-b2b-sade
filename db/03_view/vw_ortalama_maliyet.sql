CREATE OR REPLACE VIEW vw_ortalama_maliyet AS
SELECT s.isletme_id,
       h.varyant_id,
       v.sku,
       SUM(h.miktar) AS giris_miktari,
       round(SUM(h.miktar * h.birim_maliyet) / SUM(h.miktar), 4) AS ortalama_maliyet
  FROM Stok_Hareketleri h
  JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id
  JOIN Urun_Varyantlari v ON v.varyant_id = h.varyant_id
  JOIN Depo_Lokasyonlari l ON l.lokasyon_id = h.lokasyon_id
  JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
  JOIN Depolar d ON d.depo_id = b.depo_id
  JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
 WHERE t.yon = 1
   AND t.kod <> 'TRANSFER_GIRIS'
   AND h.birim_maliyet IS NOT NULL
 GROUP BY s.isletme_id, h.varyant_id, v.sku;
