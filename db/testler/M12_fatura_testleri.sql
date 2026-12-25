-- Modül M12 (Fatura, Tablo 79) Kısıt Doğrulama Testleri
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01-M02 verileri ve M12_fatura_veri.sql yüklenmiş olmalı
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan hata mesajı yorum olarak yazılmıştır.

-- Deneme 1 (Em-06): Vade tarihi kesim tarihinden önce fatura ekleme
-- INSERT INTO Faturalar (fatura_no, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id, para_birimi_id, kesim_tarihi, vade_tarihi) VALUES ('FTR2026999001', 'SATIS', 'TEMEL', 1, 2, (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1), 1, '2026-12-15', '2026-12-01');
-- Hata Mesajı: ERROR:  new row for relation "faturalar" violates check constraint "chk_faturalar_vade"
-- Detay: DETAIL:  Failing row contains (3, FTR2026999001, null, SATIS, TEMEL, 1, 2, 3, 1, 1.0000, 2026-12-15, 2026-12-01, 0.00, TASLAK).
-- Tetiklenen Kısıt: chk_faturalar_vade (CHECK vade_tarihi >= kesim_tarihi)

-- Deneme 2 (Em-06): Düzenleyen ile alıcı işletmeyi aynı girme
-- INSERT INTO Faturalar (fatura_no, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id, para_birimi_id, kesim_tarihi, vade_tarihi) VALUES ('FTR2026999002', 'SATIS', 'TEMEL', 1, 1, (SELECT adres_id FROM Adresler WHERE isletme_id = 1 LIMIT 1), 1, '2026-12-15', '2026-12-30');
-- Hata Mesajı: ERROR:  new row for relation "faturalar" violates check constraint "chk_faturalar_taraflar"
-- Detay: DETAIL:  Failing row contains (4, FTR2026999002, null, SATIS, TEMEL, 1, 1, 1, 1, 1.0000, 2026-12-15, 2026-12-30, 0.00, TASLAK).
-- Tetiklenen Kısıt: chk_faturalar_taraflar (CHECK duzenleyen_isletme_id <> alici_isletme_id)

-- Deneme 3 (Em-06): Geçersiz fatura tipi girme
-- INSERT INTO Faturalar (fatura_no, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id, para_birimi_id, kesim_tarihi, vade_tarihi) VALUES ('FTR2026999003', 'IRSALIYE', 'TEMEL', 1, 2, (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1), 1, '2026-12-15', '2026-12-30');
-- Hata Mesajı: ERROR:  new row for relation "faturalar" violates check constraint "chk_faturalar_tip"
-- Detay: DETAIL:  Failing row contains (5, FTR2026999003, null, IRSALIYE, TEMEL, 1, 2, 3, 1, 1.0000, 2026-12-15, 2026-12-30, 0.00, TASLAK).
-- Tetiklenen Kısıt: chk_faturalar_tip (CHECK fatura_tipi IN ('SATIS', 'IADE', 'FIYAT_FARKI', 'KUR_FARKI'))

-- Deneme 4 (Em-06): Aynı fatura numarasını ikinci kez ekleme
-- INSERT INTO Faturalar (fatura_no, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id, para_birimi_id, kesim_tarihi, vade_tarihi) VALUES ('FTR2026000001', 'SATIS', 'TEMEL', 1, 2, (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1), 1, '2026-12-15', '2026-12-30');
-- Hata Mesajı: ERROR:  duplicate key value violates unique constraint "faturalar_fatura_no_key"
-- Detay: DETAIL:  Key (fatura_no)=(FTR2026000001) already exists.
-- Tetiklenen Kısıt: faturalar_fatura_no_key (UNIQUE fatura_no)

-- =====================================================================
-- Tablo 80: Fatura_Detaylari Hatalı Giriş Testleri (Em-09)
-- Not: Her sorguyu tek tek çalıştırıp PostgreSQL'in gerçek hata metnini
--      yorum satırı olarak altına yapıştır.
-- =====================================================================

-- Test 1: Hem irsaliye_detay_id hem aciklama dolu (chk_fatura_detaylari_kaynak_tek beklenir)
INSERT INTO Fatura_Detaylari (fatura_id, irsaliye_detay_id, aciklama, miktar, birim_fiyat, kdv_orani)
VALUES (
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari ORDER BY irsaliye_detay_id LIMIT 1),
    'Hem irsaliye hem açıklama',
    5.000, 100.00, 20.00
);

-- Test 2: Hem irsaliye_detay_id hem aciklama boş (chk_fatura_detaylari_kaynak_tek beklenir)
INSERT INTO Fatura_Detaylari (fatura_id, irsaliye_detay_id, aciklama, miktar, birim_fiyat, kdv_orani)
VALUES (
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    NULL,
    NULL,
    5.000, 100.00, 20.00
);

-- Test 3: Negatif miktar (chk_fatura_detaylari_miktar beklenir)
INSERT INTO Fatura_Detaylari (fatura_id, aciklama, miktar, birim_fiyat, kdv_orani)
VALUES (
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    'Negatif miktar denemesi',
    -3.000, 100.00, 20.00
);

-- Test 4: İskonto oranı 120 (chk_fatura_detaylari_iskonto_orani beklenir)
INSERT INTO Fatura_Detaylari (fatura_id, aciklama, miktar, birim_fiyat, iskonto_orani, kdv_orani)
VALUES (
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    'Geçersiz iskonto denemesi',
    1.000, 100.00, 120.00, 20.00
);


-- Test 1 çıktısı:
-- ERROR:  new row for relation "fatura_detaylari" violates check constraint "chk_fatura_detaylari_kaynak_tek"

-- Test 2 çıktısı:
-- ERROR:  new row for relation "fatura_detaylari" violates check constraint "chk_fatura_detaylari_kaynak_tek"

-- Test 3 çıktısı:
-- ERROR:  new row for relation "fatura_detaylari" violates check constraint "chk_fatura_detaylari_miktar"

-- Test 4 çıktısı:
-- ERROR:  new row for relation "fatura_detaylari" violates check constraint "chk_fatura_detaylari_iskonto_orani"

-- trg_belge_toplam (Zk-01): fatura genel_toplam'ı kalemlerden hesaplanır (iskonto düşülür, KDV eklenir, tevkifat KDV'den düşer)

-- Kontrol 1 (Zk-01): Örnek veriden sonra FTR2026000001 toplamı: 10 x 250 x 0,95 x 1,20 = 2850,00 ve 1500 x 1,20 = 1800,00
-- SELECT genel_toplam FROM Faturalar WHERE fatura_no = 'FTR2026000001';
-- Sonuç: 4650.00

-- Kontrol 2 (Zk-01): Nakliye satırına %50 tevkifat: 1500 x (1 + 0,20 x 0,50) = 1650,00, toplam 2850,00 + 1650,00
-- BEGIN;
-- UPDATE Fatura_Detaylari SET tevkifat_orani = 50 WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001') AND aciklama IS NOT NULL;
-- SELECT genel_toplam FROM Faturalar WHERE fatura_no = 'FTR2026000001';
-- ROLLBACK;
-- Sonuç: 4500.00

-- Kontrol 3 (Zk-01): Mal satırı silinince toplam yalnızca nakliye satırına düşer
-- BEGIN;
-- DELETE FROM Fatura_Detaylari WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001') AND irsaliye_detay_id IS NOT NULL;
-- SELECT genel_toplam FROM Faturalar WHERE fatura_no = 'FTR2026000001';
-- ROLLBACK;
-- Sonuç: 1800.00

-- mv_satis_karlilik (Yo-16): satış ve brüt kâr; görünüm kurulumda boş oluşur, veri yüklendikten sonra yenilenir

-- Kontrol 4 (Yo-16): FTR2026000001'in mal satırı: satış 10 x 250 x 0,95 = 2375,00, maliyet 10 x 9,80 = 98,00, brüt kâr 2277,00 (nakliye satırı ve taslak fatura sayılmaz)
-- BEGIN;
-- REFRESH MATERIALIZED VIEW mv_satis_karlilik;
-- SELECT isletme_id, ay, kategori, marka, satis_tutari, maliyet_tutari, brut_kar FROM mv_satis_karlilik;
-- ROLLBACK;
-- Sonuç: (1, 2027-01-01, Tek Kullanımlık Sarf Malzemeleri, Beybi, 2375.00, 98.00, 2277.00)

-- Kontrol 5 (Yo-16): Fatura iptal edilse de yenilenmeyen görünüm eski satışı gösterir, REFRESH sonrası satış listeden düşer
-- BEGIN;
-- REFRESH MATERIALIZED VIEW mv_satis_karlilik;
-- UPDATE Faturalar SET durum = 'IPTAL' WHERE fatura_no = 'FTR2026000001';
-- CREATE TEMP TABLE once ON COMMIT DROP AS SELECT count(*) AS satir FROM mv_satis_karlilik;
-- REFRESH MATERIALIZED VIEW mv_satis_karlilik;
-- SELECT (SELECT satir FROM once) AS yenilemeden_once, count(*) AS yenilemeden_sonra FROM mv_satis_karlilik;
-- ROLLBACK;
-- Sonuç: (1, 0)

-- sp_irsaliyelerden_fatura_kes (Yo-17)
-- Not: CALL argümanında alt sorgu kullanılamadığı için temiz kurulumdaki kimlikler yazılır:
--      irsaliye 1 = IRS-2027-000001 (SEVK, onaylı), irsaliye 2 = IRS-2027-000002 (IADE, taslak).

-- Kontrol 6 (Yo-17): IRS-2027-000001'den taslak fatura: 490 x 13,00 x 1,10 = 7007,00; cariye kayıt yazılmaz
-- BEGIN;
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1], '2027-01-25', 45);
-- SELECT f.fatura_tipi, f.durum, f.duzenleyen_isletme_id, f.alici_isletme_id, f.vade_tarihi, f.genel_toplam, (SELECT count(*) FROM Cari_Hareketler c WHERE c.fatura_id = f.fatura_id) AS cari_kaydi FROM Faturalar f ORDER BY f.fatura_id DESC LIMIT 1;
-- ROLLBACK;
-- Sonuç: (SATIS, TASLAK, 1, 2, 2027-03-11, 7007.00, 0)

-- Kontrol 7 (Yo-17): Kalemler: 500 adedin 10'u FTR2026000001'de faturalandığı için 490 kalır (özel fiyat 13,00), 50 adet mal fazlası bedelsizdir
-- BEGIN;
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1], '2027-01-25', 45);
-- SELECT miktar, birim_fiyat, kdv_orani FROM Fatura_Detaylari WHERE fatura_id = (SELECT max(fatura_id) FROM Faturalar) ORDER BY irsaliye_detay_id;
-- ROLLBACK;
-- Sonuç: (490.000, 13.00, 10.00); (50.000, 0.00, 10.00)

-- Kontrol 8 (Yo-17): Önceki fatura iptal edilince kalemin tamamı (500) yeniden faturalanabilir
-- BEGIN;
-- UPDATE Faturalar SET durum = 'IPTAL' WHERE fatura_no = 'FTR2026000001';
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1], '2027-01-25');
-- SELECT max(miktar) FROM Fatura_Detaylari WHERE fatura_id = (SELECT max(fatura_id) FROM Faturalar);
-- ROLLBACK;
-- Sonuç: 500.000

-- Kontrol 9 (Yo-17): İade irsaliyesinden IADE faturası: düzenleyen Marmara (2), alıcı Anadolu (1), fiyat yine Anadolu - Marmara özel fiyatı: 20 x 13,00 x 1,10
-- BEGIN;
-- UPDATE Irsaliyeler SET durum = 'ONAYLANDI' WHERE irsaliye_no = 'IRS-2027-000002';
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[2], '2027-02-05');
-- SELECT fatura_tipi, duzenleyen_isletme_id, alici_isletme_id, genel_toplam FROM Faturalar ORDER BY fatura_id DESC LIMIT 1;
-- ROLLBACK;
-- Sonuç: (IADE, 2, 1, 286.00)

-- Deneme 5 (Yo-17): Aynı irsaliyeyi ikinci kez faturalama
-- BEGIN;
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1], '2027-01-25');
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1], '2027-01-26');
-- ROLLBACK;
-- Hata Mesajı: ERROR:  İrsaliyelerde faturalanacak kalem kalmamış ({1})
-- Tetiklenen Kısıt: sp_irsaliyelerden_fatura_kes (prosedür: faturalanmış miktar yeniden faturalanamaz)

-- Deneme 6 (Yo-17): Taslak irsaliyeyi faturalama
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[2], '2027-02-05');
-- Hata Mesajı: ERROR:  Yalnızca ONAYLANDI durumundaki irsaliye faturalanır (IRS-2027-000002, durum: TASLAK)
-- Tetiklenen Kısıt: sp_irsaliyelerden_fatura_kes (prosedür: irsaliye onaylı olmalı)

-- Deneme 7 (Yo-17): Tarafları farklı iki irsaliyeyi tek faturada birleştirme
-- BEGIN;
-- UPDATE Irsaliyeler SET durum = 'ONAYLANDI' WHERE irsaliye_no = 'IRS-2027-000002';
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1, 2], '2027-02-05');
-- ROLLBACK;
-- Hata Mesajı: ERROR:  İrsaliyeler tek faturada birleştirilemez: gönderen, alıcı ve irsaliye tipi aynı olmalı
-- Tetiklenen Kısıt: sp_irsaliyelerden_fatura_kes (prosedür: gönderen, alıcı ve tip aynı olmalı)

-- Deneme 8 (Yo-17): Listede olmayan irsaliye
-- CALL sp_irsaliyelerden_fatura_kes(ARRAY[1, 999], '2027-01-25');
-- Hata Mesajı: ERROR:  İrsaliye listesi boş ya da listede olmayan bir irsaliye var ({1,999})
-- Tetiklenen Kısıt: sp_irsaliyelerden_fatura_kes (prosedür: listedeki her irsaliye kayıtlı olmalı)
