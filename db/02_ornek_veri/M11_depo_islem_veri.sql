-- Modül M11 Örnek Verileri: Depo İşlemleri (74, 76)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M04 verileri ve M06_depo_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. Depolar Anadolu Tedarik'in DEP-MRK-01 ve DEP-SOG-01 depolarıdır.

-- 1. Depo_Transferleri (74) — merkezden soğuk depoya bir talep, soğuk depodan merkeze onaylanmış bir transfer
INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, onaylayan_id, durum, talep_tarihi) VALUES
    ('TRF-2027-0001', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), NULL, 'TALEP', '2027-01-05 09:00:00+03'),
    ('TRF-2027-0002', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'ONAY', '2027-01-08 11:15:00+03');

-- 2. Stok_Sayimlari (76) — soğuk depoda açık bir spot sayım (iki deponun açılış sayımı M06_depo_veri.sql'de)
INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES
    ('SAY-2027-0002', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), 'SPOT', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-01-10 14:00:00+03', 'ACIK');

-- 3. Transfer_Detaylari (75) — iki transferde birer kalem, henüz teslim alınmadı
INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, lot_id, kaynak_lokasyon_id, hedef_lokasyon_id, gonderilen_miktar, teslim_alinan_miktar) VALUES
    ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), 100, NULL),
    ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), 200, NULL);

-- 4. Stok_Sayim_Detaylari (77) — spot sayımda 5 adet eksik; fark otomatik hesaplanır
INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar) VALUES
    ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 800, 795);

-- Stok_Hareketleri (78) burada elle yazılmaz: açılış girişleri M06'da, sevk çıkışlarını M09'da trg_irsaliye_stok yazar.
-- Aşağıda spot sayım onaylanır (trg_sayim_onay 5 adet SAYIM_EKSIK yazar) ve TRF-2027-0002 yola çıkıp 195 adet teslim alınarak
-- tamamlanır (trg_transfer_hareket 200 TRANSFER_CIKIS, 195 TRANSFER_GIRIS yazar; 5 adet fire vw_transfer_fire'da görünür).

BEGIN;
DO $$ BEGIN PERFORM set_config('app.kullanici_id', (SELECT kullanici_id::TEXT FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), true); END $$;

UPDATE Stok_Sayimlari SET durum = 'ONAYLANDI' WHERE sayim_no = 'SAY-2027-0002';

UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0002';
UPDATE Transfer_Detaylari SET teslim_alinan_miktar = 195 WHERE transfer_id = (SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002');
UPDATE Depo_Transferleri SET durum = 'TAMAM' WHERE transfer_no = 'TRF-2027-0002';
COMMIT;
