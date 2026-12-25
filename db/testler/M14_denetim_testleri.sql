-- Modül M14 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Bugra
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql, M03_rbac_veri.sql ve M14_denetim_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Bu-08): Sistem_Loglari için geçersiz islem değeri ekleme
-- INSERT INTO Sistem_Loglari (kullanici_id, tablo_adi, kayit_id, islem) VALUES (1, 'Isletmeler', 1, 'SELECT');
-- Hata Mesajı: ERROR: new row for relation "sistem_loglari" violates check constraint "chk_sistem_loglari_islem"
-- Detay: Failing row contains (4, 1, Isletmeler, 1, SELECT, null, null, ...).
-- Tetiklenen Kısıt: chk_sistem_loglari_islem (CHECK islem IN ('INSERT', 'UPDATE', 'DELETE') kısıtı)

-- --- Tur 5 Test Senaryoları (Bu-13) ---
-- Not: Bu ortamda .env / yerel PostgreSQL kimlik bilgileri bulunmadığından aşağıdaki denemeler çalıştırılamadı;
--      yerel PostgreSQL'de çalıştırılıp gerçek sonuç kopyalanmalıdır.

-- Kontrol 1 (Bu-13): Urun_Varyantlari güncellemesinde Sistem_Loglari'na JSONB eski/yeni kayıt düşer
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Urun_Varyantlari SET liste_fiyati = liste_fiyati + 1 WHERE sku = 'ELD-NTR-001-S';
-- SELECT tablo_adi, kayit_id, islem, kullanici_id, eski_veri->>'liste_fiyati' AS eski, yeni_veri->>'liste_fiyati' AS yeni
--   FROM Sistem_Loglari WHERE tablo_adi = 'urun_varyantlari' ORDER BY log_id DESC LIMIT 1;
-- ROLLBACK;
