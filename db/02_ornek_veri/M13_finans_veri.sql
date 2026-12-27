-- Modül M13 Örnek Verileri: Ödeme ve Finans (Tablo 84-88)
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M03_rbac_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez. Başka tablolara bağlanan değerler alt sorguyla alınır.

-- 1. Odeme_Yontemleri (84) — 7 yöntem
INSERT INTO Odeme_Yontemleri (kod, ad, cek_senet_gerektirir_mi, valor_gun) VALUES
    ('HAVALE_EFT', 'Havale / EFT',        FALSE, 0),
    ('NAKIT',      'Nakit',               FALSE, 0),
    ('KREDI_KARTI','Kredi Kartı',         FALSE, 1),
    ('DBS',        'Doğrudan Borçlandırma Sistemi', FALSE, 0),
    ('CEK',        'Çek',                 TRUE,  0),
    ('SENET',      'Senet',               TRUE,  0),
    ('MAHSUP',     'Mahsup',              FALSE, 0);

-- 2. Banka_Hesaplari (85) — 2 hesap (biri vadesiz, biri DBS)
INSERT INTO Banka_Hesaplari (isletme_id, banka_id, para_birimi_id, iban, hesap_tipi) VALUES
(
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT banka_id FROM Bankalar ORDER BY banka_id LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'TR330006100519786457841326', 'VADESIZ'
),
(
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT banka_id FROM Bankalar ORDER BY banka_id OFFSET 1 LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'TR120006200000112345678901', 'DBS'
);

-- 3. Kasalar (86) — 1 kasa
INSERT INTO Kasalar (sube_id, para_birimi_id, kod, ad, sorumlu_id) VALUES
(
    (SELECT sube_id FROM Isletme_Subeleri ORDER BY sube_id LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    'KASA-001', 'Merkez Nakit Kasası',
    (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1)
);

-- 4. Cek_Senetler (87) — 1 çek (bankalı, Anadolu keşideci, Marmara alacaklı), 1 senet (bankasız, Marmara keşideci, Anadolu alacaklı)
INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, alacakli_isletme_id,
                          para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi, durum) VALUES
(
    'CEK', 'PRT-2027-0001', 'CK-123456',
    (SELECT banka_id FROM Bankalar ORDER BY banka_id LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    15000.00, '2027-01-05', '2027-02-05', 'PORTFOYDE'
),
(
    'SENET', 'PRT-2027-0002', 'SN-000789',
    NULL,
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    8000.00, '2027-01-05', '2027-03-05', 'PORTFOYDE'
);

-- 5. Odemeler (88) — 3 ödeme: havale (iki tarafın banka hesabı), çek (portföydeki çek), iptal edilmiş nakit (Anadolu'nun kasasına)
-- Not: trg_odeme_cari, ONAYLANDI eklenen iki ödeme için parayı alan (alacaklı) - ödeyen (borçlu) arasına alacak kaydı açar; IPTAL ödeme cariye yazılmaz.
INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, kur_degeri,
                      tutar, odeme_tarihi, dekont_no, cek_senet_id, odeyen_kasa_id, odeyen_banka_hesap_id,
                      alan_kasa_id, alan_banka_hesap_id, durum) VALUES
(
    'ODM-2027-0001',
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    1, 7000.00, '2027-01-08', 'DKT-998877',
    NULL, NULL,
    (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR330006100519786457841326'),
    NULL,
    (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR120006200000112345678901'),
    'ONAYLANDI'
),
(
    'ODM-2027-0002',
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'CEK'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    1, 15000.00, '2027-01-09', NULL,
    (SELECT cek_senet_id FROM Cek_Senetler WHERE portfoy_no = 'PRT-2027-0001'),
    NULL, NULL, NULL, NULL,
    'ONAYLANDI'
),
(
    'ODM-2027-0003',
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1),
    (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1),
    (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    1, 500.00, '2027-01-10', NULL,
    NULL, NULL, NULL,
    (SELECT kasa_id FROM Kasalar WHERE kod = 'KASA-001'),
    NULL,
    'IPTAL'
);

-- ============================================================================
-- Em-07: Cari_Risk_Limitleri (93) Örnek Verileri
-- ============================================================================

INSERT INTO Cari_Risk_Limitleri (
    alacakli_isletme_id, borclu_isletme_id, para_birimi_id,
    acik_hesap_limiti, cek_senet_limiti, siparis_engelle_mi
) VALUES
    (
        1,
        2,
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        150000.00,
        250000.00,
        TRUE
    ),
    (
        2,
        1,
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        50000.00,
        0.00,
        TRUE
    );

-- =====================================================================
-- Em-10: Cari_Hareketler (92) Örnek Verileri - Açılış Devri Satırları
-- =====================================================================

INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, fatura_id, odeme_id,
    ters_kayit_mi, para_birimi_id, borc_tutari, alacak_tutari,
    kur_degeri, vade_tarihi
) VALUES
    -- Açılış devri 1: İşletme 1'in İşletme 2'den devreden borç bakiyesi
    (
        1,
        2,
        NULL,
        NULL,
        FALSE,
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        25000.00,
        0.00,
        1.0000,
        '2027-01-31'
    ),
    -- Açılış devri 2: İşletme 2'nin İşletme 1'den devreden alacak bakiyesi
    (
        2,
        1,
        NULL,
        NULL,
        FALSE,
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        0.00,
        10000.00,
        1.0000,
        '2027-02-15'
    );
    -- =====================================================================
-- Em-14: Odeme kapatma ornek verisi
-- Tek odeme (5000.00 TL) iki faturayi kapatir:
--   FTR2026000001 (4650.00 TL) -> tam kapali (4650.00 TL)
--   FTR2026000003 ( 600.00 TL) -> kismi kapali (350.00 TL)
--   FTR2026000004 ( 480.00 TL) -> acik (kapatma yok)
-- =====================================================================
INSERT INTO Odemeler (
    odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id,
    para_birimi_id, tutar, kur_degeri, odeme_tarihi, durum
) VALUES (
    'ODM-2027-0004',
    2,
    1,
    (SELECT yontem_id FROM Odeme_Yontemleri LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
    5000.00,
    1.0000,
    '2027-01-20',
    'ONAYLANDI'
);

INSERT INTO Odeme_Kapatmalari (odeme_id, fatura_id, tutar)
VALUES
    (
        (SELECT odeme_id FROM Odemeler WHERE odeme_no = 'ODM-2027-0004'),
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
        4650.00
    ),
    (
        (SELECT odeme_id FROM Odemeler WHERE odeme_no = 'ODM-2027-0004'),
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000003'),
        350.00
    );

-- Yo-20: Satış kârlılık raporu (materialized view) örnek veri yüklendikten sonra doldurulur.
-- Kurulumda boş oluşturulur; fatura ve stok verisi değiştikçe aynı komutla yeniden hesaplanır.
REFRESH MATERIALIZED VIEW mv_satis_karlilik;
