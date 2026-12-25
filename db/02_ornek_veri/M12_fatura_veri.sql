-- Modül M12 (Fatura, Tablo 79) Örnek Verileri
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql yüklü olmalı
-- Not: 2 fatura (her ikisi de başlangıçta TASLAK; 80_fatura_detaylari eklenince ONAYLANDI'ya çekilecek) eklenir.
-- Not: genel_toplam girilmez; kalemler eklenince trg_belge_toplam hesaplar (FTR2026000001 = 4650.00, FTR2026000002 = 960.00).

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
    );

-- Fatura onayı (Zk-04): FTR2026000001 onaylanır; trg_fatura_onay_cari Anadolu (alacaklı) - Marmara (borçlu)
-- arasına 4650,00 TL borç kaydı açar. FTR2026000002 TASLAK kalır, cariye yazılmaz.
UPDATE Faturalar SET durum = 'ONAYLANDI' WHERE fatura_no = 'FTR2026000001';
