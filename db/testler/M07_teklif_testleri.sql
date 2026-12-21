-- Modül M7 (Teklif) Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql, M01-M04 verileri ve M07_teklif_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Zk-M7): Alıcı ve satıcı aynı işletme olan teklif ekleme
-- INSERT INTO Teklifler (alici_isletme_id, satici_isletme_id, para_birimi_id, teklif_no, gecerlilik_bitis, durum) VALUES ((SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 'TKL-HATA-1', '2027-02-01', 'TASLAK');
-- Hata Mesajı: ERROR: new row for relation "teklifler" violates check constraint "chk_teklifler_alici_satici"
-- Detay: DETAIL:  Failing row contains (6, 1, 1, 1, TKL-HATA-1, 1, 1.0000, 2027-02-01, 0, 0.00, TASLAK).
-- Tetiklenen Kısıt: chk_teklifler_alici_satici (CHECK alici <> satici)

-- Deneme 2 (Zk-M7): Aynı teklif numarası ve aynı revizyon numarasını ikinci kez ekleme
-- INSERT INTO Teklifler (alici_isletme_id, satici_isletme_id, para_birimi_id, teklif_no, revizyon_no, gecerlilik_bitis, durum) VALUES ((SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 'TKL-2027-0001', 1, '2027-02-01', 'TASLAK');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_teklifler_no_revizyon"
-- Detay: DETAIL:  Key (teklif_no, revizyon_no)=(TKL-2027-0001, 1) already exists.
-- Tetiklenen Kısıt: uq_teklifler_no_revizyon (UNIQUE (teklif_no, revizyon_no))

-- Deneme 3 (Zk-M7): Teklif detayında iskonto oranını 100'ün üstünde girme
-- INSERT INTO Teklif_Detaylari (teklif_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani) VALUES ((SELECT teklif_id FROM Teklifler ORDER BY teklif_id LIMIT 1), (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1), 10, 5.00, 150, 20);
-- Hata Mesajı: ERROR: new row for relation "teklif_detaylari" violates check constraint "chk_teklif_detaylari_iskonto"
-- Detay: DETAIL:  Failing row contains (6, 1, 1, 1, 10.000, 5.00, 150.00, 20.00, null).
-- Tetiklenen Kısıt: chk_teklif_detaylari_iskonto (CHECK iskonto 0-100 arası)

-- Tetikleyici ve prosedür denemeleri (Tur 4)
-- Ön koşul: db/04_fonksiyon_trigger altındaki trg_belge_toplam ve sp_tekliften_siparis_olustur dosyaları ile M08_siparis_veri.sql yüklenmiş olmalıdır.
-- Not: Veriyi değiştiren denemeler BEGIN ... ROLLBACK arasındadır, kalıcı değişiklik yapmaz.
-- Not: CALL içinde alt sorgu kullanılamaz. Kimlikler sıfırdan kuruluma göredir: 1 = TKL-2027-0001 rev. 1, 2 = rev. 2, 3 = TKL-2027-0002.

-- Kontrol 1 (Tur4): Teklife kalem eklenince genel_toplam kendiliğinden artar (7500 + 10 x 10,00 x 1,20)
-- BEGIN;
-- INSERT INTO Teklif_Detaylari (teklif_id, varyant_id, birim_id, miktar, birim_fiyat, kdv_orani) VALUES ((SELECT teklif_id FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 1), (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1), 10, 10.00, 20);
-- SELECT genel_toplam FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 1;
-- ROLLBACK;
-- Sonuç: 7620.00

-- Kontrol 2 (Tur4): KABUL edilen teklif siparişe çevrilir; teklif SIPARIS olur, sipariş toplamı teklifle aynıdır
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Teklifler SET durum = 'KABUL' WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 1;
-- CALL sp_tekliften_siparis_olustur(1);
-- SELECT t.durum, s.genel_toplam FROM Siparisler s JOIN Teklifler t ON t.teklif_id = s.teklif_id WHERE t.teklif_no = 'TKL-2027-0001' AND t.revizyon_no = 1;
-- ROLLBACK;
-- Sonuç: SIPARIS, 7500.00

-- Deneme 4 (Tur4): Siparişe dönüşmüş teklifi ikinci kez çevirme
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_tekliften_siparis_olustur(2);
-- ROLLBACK;
-- Hata Mesajı: ERROR: Yalnızca KABUL edilen teklif siparişe çevrilir (TKL-2027-0001 rev. 2, durum: SIPARIS)

-- Deneme 5 (Tur4): Kalemi olmayan teklifi çevirme
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Teklifler SET durum = 'KABUL' WHERE teklif_no = 'TKL-2027-0002';
-- CALL sp_tekliften_siparis_olustur(3);
-- ROLLBACK;
-- Hata Mesajı: ERROR: Teklifin kalemi yok (TKL-2027-0002 rev. 1)
