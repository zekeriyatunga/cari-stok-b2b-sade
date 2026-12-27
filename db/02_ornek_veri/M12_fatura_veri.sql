-- Modül M12 (Fatura, Tablo 79) Örnek Verileri
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql yüklü olmalı
-- Not: 4 fatura (hepsi başlangıçta TASLAK; Fatura_Detaylari eklendikten sonra ONAYLANDI'ya çekilir) eklenir.
-- Not: genel_toplam girilmez; kalemler eklenince trg_belge_toplam hesaplar (FTR2026000001 = 4650.00, FTR2026000002 = 960.00, FTR2026000003 = 600.00, FTR2026000004 = 480.00).

INSERT INTO Faturalar (
    fatura_no, ettn, fatura_tipi, senaryo,
    duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id,
    para_birimi_id, kur_degeri, kesim_tarihi, vade_tarihi, durum
) VALUES
    (
        'FTR2026000001',
        '550e8400-e29b-41d4-a716-446655440001',
        'SATIS',
        'TICARI',
        1,
        2,
        (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1),
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        1.0000,
        '2027-01-22',
        '2027-02-22',
        'TASLAK'
    ),
    (
        'FTR2026000002',
        NULL,
        'SATIS',
        'TEMEL',
        1,
        2,
        (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1),
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        1.0000,
        '2027-01-25',
        '2027-02-25',
        'TASLAK'
    ),
    -- Em-14: ödeme kapatma demosu için iki onaylı fatura daha: FTR2026000003 kısmen kapatılır, FTR2026000004 açık kalır
    (
        'FTR2026000003',
        NULL,
        'SATIS',
        'TEMEL',
        1,
        2,
        (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1),
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        1.0000,
        '2027-02-10',
        '2027-03-12',
        'TASLAK'
    ),
    (
        'FTR2026000004',
        NULL,
        'SATIS',
        'TEMEL',
        1,
        2,
        (SELECT adres_id FROM Adresler WHERE isletme_id = 2 LIMIT 1),
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        1.0000,
        '2027-02-15',
        '2027-03-17',
        'TASLAK'
    );

 -- =====================================================================
-- Tablo 80: Fatura_Detaylari Örnek Verileri (Em-09)
-- Ön koşul: M09_lojistik_veri.sql (Irsaliye_Detaylari) yüklü olmalı
-- =====================================================================

INSERT INTO Fatura_Detaylari (
    fatura_id, irsaliye_detay_id, aciklama,
    miktar, birim_fiyat, iskonto_orani, kdv_orani, tevkifat_orani
) VALUES
    -- FTR2026000001: İrsaliye kalemine bağlı mal satırı
    (
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
        (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari ORDER BY irsaliye_detay_id LIMIT 1),
        NULL,
        10.000,
        250.00,
        5.00,
        20.00,
        0.00
    ),
    -- FTR2026000001: Açıklamalı hizmet / nakliye satırı
    (
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
        NULL,
        'Nakliye ve sigorta bedeli',
        1.000,
        1500.00,
        0.00,
        20.00,
        0.00
    ),
    -- FTR2026000002: Açıklamalı fiyat farkı satırı
    (
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000002'),
        NULL,
        'Dönem sonu fiyat farkı yansıtması',
        1.000,
        800.00,
        0.00,
        20.00,
        0.00
    ),
    -- FTR2026000003: Açıklamalı hizmet satırı (500 + %20 KDV = 600,00 TL)
    (
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000003'),
        NULL,
        'Depo düzenleme danışmanlık hizmeti',
        1.000,
        500.00,
        0.00,
        20.00,
        0.00
    ),
    -- FTR2026000004: Açıklamalı hizmet satırı (400 + %20 KDV = 480,00 TL)
    (
        (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000004'),
        NULL,
        'Raf etiketleme hizmeti',
        1.000,
        400.00,
        0.00,
        20.00,
        0.00
    );

-- Fatura onayı (Zk-04): FTR2026000001, 0003 ve 0004 onaylanır; trg_fatura_onay_cari her biri için Anadolu (alacaklı) -
-- Marmara (borçlu) arasına tek borç kaydı açar: 4650,00 + 600,00 + 480,00 TL. FTR2026000002 TASLAK kalır, cariye yazılmaz.
-- Em-14: M13'teki ödeme FTR2026000001'i tam, FTR2026000003'ü kısmen kapatır; FTR2026000004 açık kalır.
UPDATE Faturalar SET durum = 'ONAYLANDI' WHERE fatura_no IN ('FTR2026000001', 'FTR2026000003', 'FTR2026000004');
