-- Modül M12 (Fatura, Tablo 79) Örnek Verileri
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql yüklü olmalı
-- Not: 2 fatura (her ikisi de başlangıçta TASLAK; 80_fatura_detaylari eklenince ONAYLANDI'ya çekilecek) eklenir.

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
