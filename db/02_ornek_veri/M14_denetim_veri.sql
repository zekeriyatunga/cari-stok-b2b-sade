-- Modül M14 Örnek Verileri: Denetim
-- Sahibi: Bugra
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M03_rbac_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar.

-- 1. Sistem_Loglari (95) — INSERT, UPDATE ve DELETE denetim kayıtları (JSONB)
INSERT INTO Sistem_Loglari (kullanici_id, tablo_adi, kayit_id, islem, eski_veri, yeni_veri) VALUES
(
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'),
    'Isletmeler',
    1,
    'INSERT',
    NULL,
    '{"vergi_no": "1234567890", "unvan": "Anadolu Medikal ve Endüstriyel Tedarik Ticaret A.Ş.", "aktif_mi": true}'::jsonb
),
(
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'),
    'Depolar',
    1,
    'UPDATE',
    '{"kod": "DEP-MRK-01", "min_sicaklik_c": 15.00, "max_sicaklik_c": 25.00}'::jsonb,
    '{"kod": "DEP-MRK-01", "min_sicaklik_c": 16.00, "max_sicaklik_c": 24.00}'::jsonb
),
(
    NULL,
    'Musteri_Ozel_Fiyatlar',
    1,
    'DELETE',
    '{"alici_isletme_id": 2, "ozel_fiyat": 13.50}'::jsonb,
    NULL
);
