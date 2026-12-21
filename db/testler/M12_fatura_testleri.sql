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