-- Modül M3 Örnek Verileri: Roller ve Kullanıcılar (RBAC)
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql, M01_referans_veri.sql ve M02_isletme_veri.sql yüklenmiş olmalıdır.

-- 1. Roller (15) — Sistemdeki 8 aktör rolü
INSERT INTO Roller (kod, ad) VALUES
    ('SUPER_ADMIN', 'Süper Admin'),
    ('FIRMA_YONETICI', 'Firma Yöneticisi'),
    ('SATINALMA', 'Satın Alma Uzmanı'),
    ('SATIS', 'Satış Uzmanı'),
    ('DEPO', 'Depo Sorumlusu'),
    ('URETIM_KALITE', 'Üretim ve Kalite Sorumlusu'),
    ('LOJISTIK', 'Lojistik ve Sevkiyat Sorumlusu'),
    ('MUHASEBE', 'Muhasebe Uzmanı');

-- 2. Kullanıcılar (18) — şifreler yalnızca geliştirme ortamı içindir, gerçek ortamda kullanılmaz
INSERT INTO Kullanicilar (isletme_id, kullanici_adi, email, sifre_hash, ad, soyad, aktif_mi) VALUES
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    'zekeriya.admin',
    'zekeriya@anadolutedarik.com',
    crypt('Admin.Dev.2027', gen_salt('bf', 12)),
    'Zekeriya',
    'Tunga',
    TRUE
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    'marmara.satinalma',
    'satinalma@marmarasaglik.com',
    crypt('Satinalma.Dev.2027', gen_salt('bf', 12)),
    'Mehmet',
    'Aydın',
    TRUE
);

-- 3. Kullanıcı Rolleri (19)
INSERT INTO Kullanici_Rolleri (kullanici_id, rol_id, atayan_id) VALUES
(
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'),
    (SELECT rol_id FROM Roller WHERE kod = 'SUPER_ADMIN'),
    NULL
),
(
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'marmara.satinalma'),
    (SELECT rol_id FROM Roller WHERE kod = 'SATINALMA'),
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin')
);
