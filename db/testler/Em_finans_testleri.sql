-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-14)
-- Dosya   : Em_finans_testleri.sql
-- Açıklama: Odeme_Kapatmalari örnek verisi ve görünüm doğrulamaları
-- =====================================================================

SELECT * FROM Odeme_Kapatmalari ORDER BY odeme_id, fatura_id;
/*
 odeme_id | fatura_id |  tutar
----------+-----------+---------
        4 |         1 | 4650.00
        4 |         3 |  350.00
(2 rows)
*/

SELECT fatura_no, genel_toplam, odenen_tutar, kalan_tutar, odeme_durumu
FROM vw_fatura_odeme_durumu
ORDER BY fatura_id;
/*
   fatura_no   | genel_toplam | odenen_tutar | kalan_tutar | odeme_durumu
---------------+--------------+--------------+-------------+--------------
 FTR2026000001 |      4650.00 |      4650.00 |        0.00 | KAPALI
 FTR2026000002 |       960.00 |            0 |      960.00 | ACIK
 FTR2026000003 |       600.00 |       350.00 |      250.00 | KISMI
 FTR2026000004 |       480.00 |            0 |      480.00 | ACIK
(4 rows)
-- Üç durum: KAPALI (0001), KISMI (0003), ACIK (0004). 0002 TASLAK faturadır, cariye yazılmamıştır;
-- görünüm onu da kapatılmamış olarak ACIK gösterir.
*/

-- Elle kontrol (Anadolu = 1 alacaklı, Marmara = 2 borçlu):
--   borç  = 25000 (açılış devri) + 4650 + 600 + 480 (onaylı faturalar)   = 30730.00
--   alacak= 5000 (ODM-2027-0004; trg_odeme_cari)                          =  5000.00
--   bakiye= 30730 - 5000                                                  = 25730.00
-- İkinci satır (2 → 1): ODM-2027-0001 (7000) + ODM-2027-0002 (15000) + açılış devri 10000 alacak = -32000.00
SELECT alacakli_isletme_id, borclu_isletme_id, toplam_borc, toplam_alacak, bakiye FROM vw_cari_bakiye ORDER BY alacakli_isletme_id;
/*
 alacakli_isletme_id | borclu_isletme_id | toplam_borc | toplam_alacak |  bakiye
---------------------+-------------------+-------------+---------------+-----------
                   1 |                 2 |    30730.00 |       5000.00 |  25730.00
                   2 |                 1 |        0.00 |      32000.00 | -32000.00
*/

-- Yaşlandırma toplamı cari bakiyeyle aynı olmalı; vadeler 2027'de olduğu için bugün hepsi "vadesi gelmemiş" sütununda.
-- (CURRENT_DATE'e bağlıdır: vadeler geçtikçe tutarlar gecikme sütunlarına kayar, toplam değişmez.)
SELECT alacakli_isletme_id, borclu_isletme_id, vadesi_gelmemis, toplam_bakiye FROM vw_cari_yaslandirma ORDER BY alacakli_isletme_id;
/*
 alacakli_isletme_id | borclu_isletme_id | vadesi_gelmemis | toplam_bakiye
---------------------+-------------------+-----------------+---------------
                   1 |                 2 |        25730.00 |      25730.00
                   2 |                 1 |       -32000.00 |     -32000.00
*/
