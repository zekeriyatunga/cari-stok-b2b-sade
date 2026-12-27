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
        4 |         2 |  350.00
(2 rows)
*/

SELECT fatura_no, genel_toplam, odenen_tutar, kalan_tutar, odeme_durumu
FROM vw_fatura_odeme_durumu
ORDER BY fatura_id;
/*
   fatura_no   | genel_toplam | odenen_tutar | kalan_tutar | odeme_durumu
---------------+--------------+--------------+-------------+--------------
 FTR2026000001 |      4650.00 |      4650.00 |        0.00 | ODENDI
 FTR2026000002 |       960.00 |       350.00 |      610.00 | KISMI
(2 rows)
*/

SELECT * FROM vw_cari_bakiye;
SELECT * FROM vw_cari_yaslandirma;
