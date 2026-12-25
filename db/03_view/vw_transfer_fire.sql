CREATE OR REPLACE VIEW vw_transfer_fire AS
SELECT s.isletme_id,
       t.transfer_id,
       t.transfer_no,
       t.durum,
       kd.kod AS kaynak_depo,
       hd.kod AS hedef_depo,
       d.transfer_detay_id,
       d.varyant_id,
       v.sku,
       l.lot_no,
       d.gonderilen_miktar,
       d.teslim_alinan_miktar,
       d.gonderilen_miktar - d.teslim_alinan_miktar AS fire_miktari,
       round((d.gonderilen_miktar - d.teslim_alinan_miktar) / d.gonderilen_miktar * 100, 2) AS fire_yuzdesi
  FROM Transfer_Detaylari d
  JOIN Depo_Transferleri t ON t.transfer_id = d.transfer_id
  JOIN Depolar kd ON kd.depo_id = t.kaynak_depo_id
  JOIN Depolar hd ON hd.depo_id = t.hedef_depo_id
  JOIN Isletme_Subeleri s ON s.sube_id = kd.sube_id
  JOIN Urun_Varyantlari v ON v.varyant_id = d.varyant_id
  LEFT JOIN Parti_Lotlar l ON l.lot_id = d.lot_id;
