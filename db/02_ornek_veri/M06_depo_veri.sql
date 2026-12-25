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

-- 6. Açılış stoğu — Stok_Bakiyeleri (47) elle yazılmaz; trg_stok_hareket_bakiye bakiyeyi stok hareketlerinden üretir.
-- Bu yüzden iki deponun açılış sayımı (Stok_Sayimlari 76, Stok_Sayim_Detaylari 77) ve SAYIM_FAZLA hareketleri (78) bu dosyadadır:
-- M08'deki rezervasyon ve M09'daki sevkiyat bu stoğa dayanır. Sonuç: S beden 1700 (LOT-2026-001), M beden 800 (LOT-2026-002), termometre 40.
-- Not: rezerve_miktar'ı M08'deki rezervasyonlarla trg_rezervasyon_bakiye doldurur.
INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES
    ('SAY-2027-0001', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'ACILIS', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 08:00:00+03', 'ONAYLANDI'),
    ('SAY-2027-0003', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), 'ACILIS', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 10:00:00+03', 'ONAYLANDI');

INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar) VALUES
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 0, 1700),
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), NULL, 0, 40),
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0003'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 0, 800);

INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, birim_maliyet, sayim_detay_id, kullanici_id, islem_tarihi) VALUES
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 1700, 9.8000, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Stok_Sayimlari s ON s.sayim_id = sd.sayim_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE s.sayim_no = 'SAY-2027-0001' AND l.barkod = 'LOC-MRK-A010101'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 09:30:00+03'),
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), NULL, 40, 120.0000, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Stok_Sayimlari s ON s.sayim_id = sd.sayim_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE s.sayim_no = 'SAY-2027-0001' AND l.barkod = 'LOC-MRK-A010201'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 09:35:00+03'),
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 800, 9.8000, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Stok_Sayimlari s ON s.sayim_id = sd.sayim_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE s.sayim_no = 'SAY-2027-0003' AND l.barkod = 'LOC-SOG-S010101'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 10:30:00+03');
