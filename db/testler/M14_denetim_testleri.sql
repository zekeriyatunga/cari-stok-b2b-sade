-- Modül M14 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Bugra
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql, M03_rbac_veri.sql ve M14_denetim_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Bu-08): Sistem_Loglari için geçersiz islem değeri ekleme
-- INSERT INTO Sistem_Loglari (kullanici_id, tablo_adi, kayit_id, islem) VALUES (1, 'Isletmeler', 1, 'SELECT');
-- Hata Mesajı: ERROR: new row for relation "sistem_loglari" violates check constraint "chk_sistem_loglari_islem"
-- Detay: Failing row contains (4, 1, Isletmeler, 1, SELECT, null, null, ...).
-- Tetiklenen Kısıt: chk_sistem_loglari_islem (CHECK islem IN ('INSERT', 'UPDATE', 'DELETE') kısıtı)
