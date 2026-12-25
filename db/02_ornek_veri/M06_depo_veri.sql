-- Modül M6 Örnek Verileri: Depo Yapısı ve Envanter
-- Sahibi: Bugra
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M04_katalog_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. INSERT sırası FK bağımlılık sırasındadır.

-- 1. Hareket_Tipleri (43) — Sözlükteki 8 hareket tipi
INSERT INTO Hareket_Tipleri (kod, ad, yon) VALUES
    ('ALIS_GIRIS', 'Alış Mal Kabul Girişi', 1),
    ('SATIS_CIKIS', 'Satış Sevkiyat Çıkışı', -1),
    ('IADE_GIRIS', 'Satış İade Girişi', 1),
    ('IADE_CIKIS', 'Alış İade Çıkışı', -1),
    ('TRANSFER_CIKIS', 'Depolar Arası Transfer Çıkışı', -1),
    ('TRANSFER_GIRIS', 'Depolar Arası Transfer Girişi', 1),
    ('SAYIM_FAZLA', 'Stok Sayım Fazlası Girişi', 1),
    ('SAYIM_EKSIK', 'Stok Sayım Eksiği Çıkışı', -1);

-- 2. Depolar (39) — 2 depo (biri ANA, biri SOGUK)
INSERT INTO Depolar (sube_id, kod, ad, depo_tipi, min_sicaklik_c, max_sicaklik_c) VALUES
(
    (
        SELECT s.sube_id
        FROM Isletme_Subeleri s
        JOIN Isletmeler i ON i.isletme_id = s.isletme_id
        WHERE i.vergi_no = '1234567890' AND s.sube_kodu = 'MRK-01'
    ),
    'DEP-MRK-01',
    'Anadolu Tedarik Merkez Ana Depo',
    'ANA',
    15.00,
    25.00
),
(
    (
        SELECT s.sube_id
        FROM Isletme_Subeleri s
        JOIN Isletmeler i ON i.isletme_id = s.isletme_id
        WHERE i.vergi_no = '1234567890' AND s.sube_kodu = 'SUB-02'
    ),
    'DEP-SOG-01',
    'Anadolu Tedarik Kuzey Soğuk Zincir Deposu',
    'SOGUK',
    2.00,
    8.00
);

-- 3. Depo_Bolgeleri (40) — Her depoya 2 bölge (toplam 4 bölge)
INSERT INTO Depo_Bolgeleri (depo_id, kod, bolge_tipi) VALUES
(
    (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'),
    'MK-01',
    'MAL_KABUL'
),
(
    (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'),
    'RAF-A',
    'RAF'
),
(
    (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'),
    'SOG-01',
    'SOGUK'
),
(
    (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'),
    'SEVK-01',
    'SEVK'
);

-- 4. Depo_Lokasyonlari (41) — Her depo için bir GENEL lokasyon ve raf gözleri (toplam 5 lokasyon)
INSERT INTO Depo_Lokasyonlari (bolge_id, koridor, raf, kat, goz, barkod, aktif_mi) VALUES
(
    (SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-MRK-01' AND b.kod = 'MK-01'),
    'GENEL', '00', '00', '00', 'LOC-MRK-GENEL', TRUE
),
(
    (SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-MRK-01' AND b.kod = 'RAF-A'),
    'A', '01', '01', '01', 'LOC-MRK-A010101', TRUE
),
(
    (SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-MRK-01' AND b.kod = 'RAF-A'),
    'A', '01', '02', '01', 'LOC-MRK-A010201', TRUE
),
(
    (SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-SOG-01' AND b.kod = 'SEVK-01'),
    'GENEL', '00', '00', '00', 'LOC-SOG-GENEL', TRUE
),
(
    (SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-SOG-01' AND b.kod = 'SOG-01'),
    'S', '01', '01', '01', 'LOC-SOG-S010101', TRUE
);

-- 5. Parti_Lotlar (44) — 3 lot (ONAYLI, KARANTINA, RED)
INSERT INTO Parti_Lotlar (varyant_id, tedarikci_isletme_id, lot_no, uretim_tarihi, son_kullanma_tarihi, kalite_durumu) VALUES
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    'LOT-2026-001',
    '2026-01-10',
    '2028-01-10',
    'ONAYLI'
),
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 1 LIMIT 1),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    'LOT-2026-002',
    '2026-06-01',
    '2028-06-01',
    'KARANTINA'
),
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 2 LIMIT 1),
    NULL,
    'LOT-2026-003',
    '2026-02-15',
    '2027-02-15',
    'RED'
);

-- 6. Stok_Bakiyeleri (47) — 3 bakiye kaydı (biri lotsuz; kullanilabilir_miktar otomatik hesaplanır)
-- Not: rezerve_miktar 0 girilir; M08'deki rezervasyonlar eklenince trg_rezervasyon_bakiye doldurur.
INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar, rezerve_miktar) VALUES
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'),
    1200.000,
    0.000
),
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 1 LIMIT 1),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'),
    800.000,
    0.000
),
(
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 3 LIMIT 1),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'),
    NULL,
    40.000,
    0.000
);
