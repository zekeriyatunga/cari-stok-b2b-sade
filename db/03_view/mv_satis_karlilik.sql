CREATE MATERIALIZED VIEW mv_satis_karlilik AS
WITH kalem AS (
    SELECT f.duzenleyen_isletme_id AS isletme_id,
           date_trunc('month', f.kesim_tarihi)::DATE AS ay,
           u.kategori_id,
           u.marka_id,
           round(fd.miktar * fd.birim_fiyat * (1 - fd.iskonto_orani / 100) * f.kur_degeri, 2) AS satis,
           round(fd.miktar * CASE WHEN i.birim_id = u.temel_birim_id THEN 1 ELSE bd.carpan END
                 * m.ortalama_maliyet, 2) AS maliyet
      FROM Faturalar f
      JOIN Fatura_Detaylari fd ON fd.fatura_id = f.fatura_id
      JOIN Irsaliye_Detaylari i ON i.irsaliye_detay_id = fd.irsaliye_detay_id
      JOIN Urun_Varyantlari v ON v.varyant_id = i.varyant_id
      JOIN Urunler u ON u.urun_id = v.urun_id
      LEFT JOIN Urun_Birim_Donusumleri bd ON bd.urun_id = u.urun_id AND bd.birim_id = i.birim_id
      LEFT JOIN vw_ortalama_maliyet m ON m.isletme_id = f.duzenleyen_isletme_id AND m.varyant_id = i.varyant_id
     WHERE f.durum = 'ONAYLANDI'
       AND f.fatura_tipi = 'SATIS'
)
SELECT k.isletme_id,
       k.ay,
       k.kategori_id,
       kt.ad AS kategori,
       k.marka_id,
       mr.ad AS marka,
       SUM(k.satis) AS satis_tutari,
       CASE WHEN count(k.maliyet) = count(*) THEN SUM(k.maliyet) END AS maliyet_tutari,
       CASE WHEN count(k.maliyet) = count(*) THEN SUM(k.satis) - SUM(k.maliyet) END AS brut_kar
  FROM kalem k
  JOIN Kategoriler kt ON kt.kategori_id = k.kategori_id
  LEFT JOIN Markalar mr ON mr.marka_id = k.marka_id
 GROUP BY k.isletme_id, k.ay, k.kategori_id, kt.ad, k.marka_id, mr.ad;
