-- Modül M11 Örnek Verileri: Depo İşlemleri (74, 76)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M04 verileri ve M06_depo_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. Depolar Anadolu Tedarik'in DEP-MRK-01 ve DEP-SOG-01 depolarıdır.

-- 1. Depo_Transferleri (74) — merkezden soğuk depoya bir talep, soğuk depodan merkeze onaylanmış bir transfer
INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, onaylayan_id, durum, talep_tarihi) VALUES
    ('TRF-2027-0001', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), NULL, 'TALEP', '2027-01-05 09:00:00+03'),
    ('TRF-2027-0002', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'ONAY', '2027-01-08 11:15:00+03');

-- 2. Stok_Sayimlari (76) — merkez depoda onaylanmış açılış sayımı, soğuk depoda açık bir spot sayım
INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES
    ('SAY-2027-0001', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'ACILIS', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 08:00:00+03', 'ONAYLANDI'),
    ('SAY-2027-0002', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), 'SPOT', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-10 14:00:00+03', 'ACIK'),
    ('SAY-2027-0003', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), 'ACILIS', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 10:00:00+03', 'ACIK');

-- 3. Transfer_Detaylari (75) — iki transferde birer kalem, henüz teslim alınmadı
INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, lot_id, kaynak_lokasyon_id, hedef_lokasyon_id, gonderilen_miktar, teslim_alinan_miktar) VALUES
    ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), 100, NULL),
    ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), 200, NULL);

-- 4. Stok_Sayim_Detaylari (77) — açılış sayımında 2 satır (biri lotsuz, sistem miktarı 0), spot sayımda 5 adet eksik; fark otomatik hesaplanır
INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar) VALUES
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 0, 1700),
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), NULL, 0, 40),
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 800, 795),
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0003'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 0, 800);

-- 5. Stok_Hareketleri (78) — açılış sayımından 2 giriş, sevk irsaliyesinden 1 çıkış; miktar hep pozitif, yönü hareket tipi verir
INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, birim_maliyet, sayim_detay_id, irsaliye_detay_id, kullanici_id, islem_tarihi) VALUES
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 1700, 9.8000, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Stok_Sayimlari s ON s.sayim_id = sd.sayim_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE s.sayim_no = 'SAY-2027-0001' AND l.barkod = 'LOC-MRK-A010101'), NULL, (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 09:30:00+03'),
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), NULL, 40, 120.0000, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Stok_Sayimlari s ON s.sayim_id = sd.sayim_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE s.sayim_no = 'SAY-2027-0001' AND l.barkod = 'LOC-MRK-A010201'), NULL, (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-02 09:35:00+03'),
    ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SATIS_CIKIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 500, NULL, NULL, (SELECT d.irsaliye_detay_id FROM Irsaliye_Detaylari d JOIN Irsaliyeler i ON i.irsaliye_id = d.irsaliye_id WHERE i.irsaliye_no = 'IRS-2027-000001' AND d.miktar = 500), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-20 08:10:00+03');

BEGIN;
DO $$ BEGIN PERFORM set_config('app.kullanici_id', (SELECT kullanici_id::TEXT FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), true); END $$;

UPDATE Stok_Sayimlari SET durum = 'ONAYLANDI' WHERE sayim_no = 'SAY-2027-0003';
UPDATE Stok_Sayimlari SET durum = 'ONAYLANDI' WHERE sayim_no = 'SAY-2027-0002';

UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0002';
UPDATE Transfer_Detaylari SET teslim_alinan_miktar = 195 WHERE transfer_id = (SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002');
UPDATE Depo_Transferleri SET durum = 'TAMAM' WHERE transfer_no = 'TRF-2027-0002';
COMMIT;
