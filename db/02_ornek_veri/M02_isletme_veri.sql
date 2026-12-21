-- Modül M2 Örnek Verileri: İşletme, Şube ve Adres
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql ve db/02_ornek_veri/M01_referans_veri.sql yüklenmiş olmalıdır.
-- Not: Buğra'nın Depolar (39) ve Yoldaş'ın Urunler (25) tabloları buradaki işletme ve şubeleri kullanır.

-- 1. İşletmeler (10) — 3 işletme (vergi dairesine dinamik bağlanır; tip: Anadolu HER_IKISI, Marmara ALICI, Ege LOJISTIK)
INSERT INTO Isletmeler (
    vergi_no, vergi_dairesi_id, isletme_tipi, mersis_no, unvan, kisa_ad,
    e_fatura_mukellefi_mi, platform_kullanicisi_mi, aktif_mi
) VALUES
(
    '1234567890',
    (SELECT vergi_dairesi_id FROM Vergi_Daireleri ORDER BY vergi_dairesi_id LIMIT 1),
    'HER_IKISI',
    '0123456789000015',
    'Anadolu Medikal ve Endüstriyel Tedarik Ticaret A.Ş.',
    'Anadolu Tedarik',
    TRUE, TRUE, TRUE
),
(
    '9876543210',
    COALESCE(
        (SELECT vergi_dairesi_id FROM Vergi_Daireleri ORDER BY vergi_dairesi_id OFFSET 1 LIMIT 1),
        (SELECT vergi_dairesi_id FROM Vergi_Daireleri ORDER BY vergi_dairesi_id LIMIT 1)
    ),
    'ALICI',
    '0987654321000019',
    'Marmara Özel Sağlık ve Hastane Hizmetleri A.Ş.',
    'Marmara Sağlık',
    TRUE, TRUE, TRUE
),
(
    '4567890123',
    COALESCE(
        (SELECT vergi_dairesi_id FROM Vergi_Daireleri ORDER BY vergi_dairesi_id OFFSET 2 LIMIT 1),
        (SELECT vergi_dairesi_id FROM Vergi_Daireleri ORDER BY vergi_dairesi_id LIMIT 1)
    ),
    'LOJISTIK',
    '0456789012300012',
    'Ege Hızlı Lojistik ve Soğuk Zincir Taşımacılık Ltd. Şti.',
    'Ege Lojistik',
    TRUE, FALSE, TRUE
);

-- 2. Adresler (12)
INSERT INTO Adresler (isletme_id, ilce_id, adres_tipi, baslik, acik_adres, posta_kodu) VALUES
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT ilce_id FROM Ilceler ORDER BY ilce_id LIMIT 1),
    'MERKEZ',
    'Anadolu Tedarik Genel Merkez',
    'Organize Sanayi Bölgesi 1. Cadde No: 14',
    '34490'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    COALESCE(
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id OFFSET 1 LIMIT 1),
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id LIMIT 1)
    ),
    'SUBE',
    'Anadolu Tedarik Kuzey Lojistik Sahası',
    'Lojistik Köyü Depolar Bulvarı No: 8',
    '34956'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    COALESCE(
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id OFFSET 2 LIMIT 1),
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id LIMIT 1)
    ),
    'MERKEZ',
    'Marmara Sağlık Merkez Kampüs',
    'Sağlık Caddesi Merkez Blok No: 1',
    '34710'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    COALESCE(
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id OFFSET 3 LIMIT 1),
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id LIMIT 1)
    ),
    'SEVK',
    'Marmara Sağlık Ek Hizmet Binası Teslimat Kapısı',
    'Yenişehir Bulvarı B Kapısı No: 42',
    '34750'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '4567890123'),
    COALESCE(
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id OFFSET 4 LIMIT 1),
        (SELECT ilce_id FROM Ilceler ORDER BY ilce_id LIMIT 1)
    ),
    'MERKEZ',
    'Ege Lojistik Merkez Garaj',
    'Nakliyeciler Sitesi 3. Blok No: 22',
    '35040'
);

-- 3. İşletme Şubeleri (13) — Bileşik FK (adres_id, isletme_id) ile kendi firmasının adresine bağlanır
INSERT INTO Isletme_Subeleri (isletme_id, adres_id, sube_kodu, ad, merkez_mi) VALUES
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Genel Merkez'),
    'MRK-01',
    'Anadolu Tedarik Merkez Şube',
    TRUE
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Kuzey Lojistik Sahası'),
    'SUB-02',
    'Anadolu Tedarik Kuzey Depo Şubesi',
    FALSE
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT adres_id FROM Adresler WHERE baslik = 'Marmara Sağlık Merkez Kampüs'),
    'MRK-01',
    'Marmara Sağlık Merkez Kampüs Şubesi',
    TRUE
);
