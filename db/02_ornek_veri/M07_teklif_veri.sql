-- Modül M7 Örnek Verileri: Teklif
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql, M03_rbac_veri.sql yüklenmiş ve
--           Yoldaş'ın ürün tabloları (Birimler, Urunler, Urun_Varyantlari) dolu olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez. Başka tablolara bağlanan değerler alt sorguyla alınır,
--      böylece sabit ID'lere bağımlı kalmaz. Alıcı = Marmara Sağlık, satıcı = Anadolu Tedarik (M05, M09 ve M12 ile aynı yön).
-- Not: genel_toplam KDV dahildir ve kalemlerle uyumludur. trg_belge_toplam kuruluysa kalemler eklenince aynı değeri hesaplar.

-- 1. Teklifler (51) — TKL-0001 iki revizyonlu, TKL-0002 kalemsiz taslak
INSERT INTO Teklifler (alici_isletme_id, satici_isletme_id, para_birimi_id, teklif_no, revizyon_no,
                       kur_degeri, gecerlilik_bitis, odeme_vadesi_gun, genel_toplam, durum) VALUES
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'TKL-2027-0001', 1, 1, '2027-02-10', 30, 7500.00, 'GONDERILDI'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'TKL-2027-0001', 2, 1, '2027-02-10', 45, 7800.00, 'KABUL'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'TKL-2027-0002', 1, 1, '2027-03-01', 0, 0.00, 'TASLAK'
);

-- 2. Teklif_Detaylari (52) — 2. revizyona 2 kalem, 1. revizyona 1 kalem
INSERT INTO Teklif_Detaylari (teklif_id, varyant_id, birim_id, miktar, birim_fiyat,
                              iskonto_orani, kdv_orani, teslim_suresi_gun) VALUES
(
    (SELECT teklif_id FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 2),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    500.000, 12.00, 5.00, 20.00, 7
),
(
    (SELECT teklif_id FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 2),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    100.000, 8.00, 0, 20.00, NULL
),
(
    (SELECT teklif_id FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 1),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    500.000, 12.50, 0, 20.00, 10
);
