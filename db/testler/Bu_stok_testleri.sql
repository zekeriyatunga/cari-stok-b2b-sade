-- Tur 6 (Bu-16): Stok ve Denetim Kuralı Testleri
-- Sahibi: Bugra
-- Ön koşul: db/sifirla.sql, db/kur.sql ve db/02_ornek_veri altındaki tüm dosyalar sırayla yüklenmiş olmalıdır.
-- Çalıştırma: psql -d cari_stok -v ON_ERROR_STOP=1 -f db/testler/Bu_stok_testleri.sql
--
-- Not: Hata beklenen denemeler (1-7) gerçekten çalıştırılır; her biri kendi BEGIN ... ROLLBACK bloğundadır.
--      Bu bölümde \set ON_ERROR_STOP off olduğu için bir denemenin hatası dosyayı durdurmaz. FEFO (8) ve
--      denetim (9) bölümleri hata vermemeli; orada ON_ERROR_STOP yeniden açılır. Her blok ROLLBACK ile
--      biter, örnek veri değişmez; dosya arka arkaya çalıştırılabilir.

\set ON_ERROR_STOP off

-- ============================================================================
-- 1. Fiziksel stoktan fazla çıkış (trg_stok_hareket_bakiye -> chk_stok_bakiyeleri_fiziksel)
-- ============================================================================
-- Deneme 1: Termometre rafında (LOC-MRK-A010201) mevcut bakiyeden fazla SAYIM_EKSIK çıkışı
BEGIN;
INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, sayim_detay_id, kullanici_id)
VALUES (
    (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_EKSIK'),
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'),
    NULL, 99999.000,
    (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE l.barkod = 'LOC-MRK-A010201' LIMIT 1),
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin')
);
ROLLBACK;
-- Beklenen Kısıt: chk_stok_bakiyeleri_fiziksel (CHECK fiziksel_miktar >= 0)
-- Gerçek PostgreSQL Hatası: ERROR:  new row for relation "stok_bakiyeleri" violates check constraint "chk_stok_bakiyeleri_fiziksel"
-- Detay: Failing row contains (2, 4, 3, null, -99959.000, 0.000, -99959.000).  (40 - 99999 = -99959; trg_stok_hareket_bakiye içinden)

-- ============================================================================
-- 2. Rezerve miktarın fiziksel miktarı aşması (trg_rezervasyon_bakiye -> chk_stok_bakiyeleri_rezerve_fiziksel)
-- ============================================================================
-- Deneme 2: Eldiven S rafındaki (LOC-MRK-A010101, LOT-2026-001) fiziksel miktardan büyük AKTIF rezervasyon
BEGIN;
INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar, durum)
VALUES (
    (SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0001' ORDER BY sd.siparis_detay_id LIMIT 1),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'),
    99999.000, 'AKTIF'
);
ROLLBACK;
-- Beklenen Kısıt: chk_stok_bakiyeleri_rezerve_fiziksel (CHECK rezerve_miktar <= fiziksel_miktar)
-- Gerçek PostgreSQL Hatası: ERROR:  new row for relation "stok_bakiyeleri" violates check constraint "chk_stok_bakiyeleri_rezerve_fiziksel"
-- Detay: Failing row contains (1, 1, 2, 1, 1150.000, 99999.000, -98849.000).  (trg_rezervasyon_bakiye içinden)

-- ============================================================================
-- 3. RED lotun sevki (trg_sevk_uygunluk)
-- ============================================================================
-- Deneme 3: kalite_durumu = 'RED' olan LOT-2026-003 lotunu irsaliye kalemine ekleme
BEGIN;
SET LOCAL app.kullanici_id = '1';
INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
VALUES (
    (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-003'),
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    5.000,
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL')
);
ROLLBACK;
-- Beklenen Kısıt: trg_sevk_uygunluk (Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir)
-- Gerçek PostgreSQL Hatası: ERROR:  Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=LOT-2026-003, durum=RED).

-- ============================================================================
-- 4. KARANTINA lotun sevki (trg_sevk_uygunluk)
-- ============================================================================
-- Deneme 4: kalite_durumu = 'KARANTINA' olan LOT-2026-002 lotunu irsaliye kalemine ekleme
BEGIN;
SET LOCAL app.kullanici_id = '1';
INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
VALUES (
    (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'),
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    10.000,
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101')
);
ROLLBACK;
-- Beklenen Kısıt: trg_sevk_uygunluk (Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir)
-- Gerçek PostgreSQL Hatası: ERROR:  Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=LOT-2026-002, durum=KARANTINA).

-- ============================================================================
-- 5. Son kullanma tarihi (SKT) geçmiş lotun sevki (trg_sevk_uygunluk)
-- ============================================================================
-- Deneme 5: ONAYLI ancak SKT'si geçmiş bir lot oluşturup sevk etmeyi deneme
BEGIN;
SET LOCAL app.kullanici_id = '1';
INSERT INTO Parti_Lotlar (varyant_id, lot_no, uretim_tarihi, son_kullanma_tarihi, kalite_durumu)
VALUES (
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'),
    'LOT-TEST-SKT-GECMIS', '2020-01-01', '2021-01-01', 'ONAYLI'
);
INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
VALUES (
    (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-TEST-SKT-GECMIS'),
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    1.000,
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101')
);
ROLLBACK;
-- Beklenen Kısıt: trg_sevk_uygunluk (Son kullanma tarihi geçmiş lot sevk edilemez)
-- Gerçek PostgreSQL Hatası: ERROR:  Son kullanma tarihi geçmiş lot sevk edilemez (lot=LOT-TEST-SKT-GECMIS, skt=2021-01-01).

-- ============================================================================
-- 6. Lot zorunlu kategoride lotsuz sevk (trg_sevk_uygunluk)
-- ============================================================================
-- Deneme 6: MED-SARF kategorisi (lot_zorunlu_mu = TRUE) ürünü ELD-NTR-001-S için lot_id = NULL sevk
BEGIN;
SET LOCAL app.kullanici_id = '1';
INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
VALUES (
    (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
    (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'),
    NULL,
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    1.000,
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101')
);
ROLLBACK;
-- Beklenen Kısıt: trg_sevk_uygunluk (Bu ürün kategorisi için lot numarası zorunludur)
-- Gerçek PostgreSQL Hatası: ERROR:  Bu ürün kategorisi için lot numarası zorunludur (varyant_id=1).

-- ============================================================================
-- 7. Stok_Hareketleri üzerinde UPDATE ve DELETE (trg_defter_degistirilemez)
-- ============================================================================
-- Deneme 7a: UPDATE engellenmeli
BEGIN;
UPDATE Stok_Hareketleri SET miktar = 1 WHERE hareket_id = (SELECT MIN(hareket_id) FROM Stok_Hareketleri);
ROLLBACK;
-- Beklenen Kısıt: trg_defter_degistirilemez (stok_hareketleri tablosunda UPDATE işlemi yasaktır)
-- Gerçek PostgreSQL Hatası: ERROR:  stok_hareketleri tablosunda UPDATE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.

-- Deneme 7b: DELETE engellenmeli
BEGIN;
DELETE FROM Stok_Hareketleri WHERE hareket_id = (SELECT MIN(hareket_id) FROM Stok_Hareketleri);
ROLLBACK;
-- Beklenen Kısıt: trg_defter_degistirilemez (stok_hareketleri tablosunda DELETE işlemi yasaktır)
-- Gerçek PostgreSQL Hatası: ERROR:  stok_hareketleri tablosunda DELETE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.

\set ON_ERROR_STOP on

-- ============================================================================
-- 8. vw_fefo_envanter: iki lotlu örnek (SKT'si yakın lot önce gelmeli)
-- ============================================================================
BEGIN;
SET LOCAL app.kullanici_id = '1';

-- SKT'si uzak lot (2029-06-01) önce eklenir, SKT'si yakın lot (2027-06-01) sonra eklenir
INSERT INTO Parti_Lotlar (varyant_id, lot_no, uretim_tarihi, son_kullanma_tarihi, kalite_durumu) VALUES
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 'LOT-FEFO-UZAK', '2026-06-01', '2029-06-01', 'ONAYLI'),
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 'LOT-FEFO-YAKIN', '2026-06-01', '2027-06-01', 'ONAYLI');

-- CALL argümanında alt sorgu kullanılamaz; kimlikler önce DO bloğunda değişkene alınır
DO $$
DECLARE
    v_lok     INT := (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL');
    v_varyant INT := (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI');
    v_uzak    INT := (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-FEFO-UZAK');
    v_yakin   INT := (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-FEFO-YAKIN');
    v_hareket BIGINT;  -- prosedürün INOUT parametresi yazılabilir bir değişken ister
BEGIN
    CALL sp_stok_hareketi_yaz(v_lok, v_varyant, v_uzak, 'GIRIS', 50, NULL, v_hareket);
    CALL sp_stok_hareketi_yaz(v_lok, v_varyant, v_yakin, 'GIRIS', 30, NULL, v_hareket);
END $$;

-- Beklenen sıra: 1) LOT-FEFO-YAKIN (2027-06-01, 30.000), 2) LOT-FEFO-UZAK (2029-06-01, 50.000)
-- Gerçek Çıktı: (LOT-FEFO-YAKIN, 2027-06-01, 30.000); (LOT-FEFO-UZAK, 2029-06-01, 50.000)  — SKT'si yakın lot önce
SELECT lot_no, son_kullanma_tarihi, kullanilabilir_miktar
  FROM vw_fefo_envanter
 WHERE sku = 'MSK-CER-3K-MAVI';

ROLLBACK;

-- ============================================================================
-- 9. trg_audit_log: sipariş güncellemesi ve Sistem_Loglari eski/yeni JSONB satırı
-- ============================================================================
BEGIN;
SET LOCAL app.kullanici_id = '1';

UPDATE Siparisler
   SET kur_degeri = kur_degeri + 0.5000
 WHERE siparis_no = 'SIP-2027-0002';

-- Beklenen: tablo_adi = 'siparisler', islem = 'UPDATE', kullanici_id = 1,
--           eski_veri->>'kur_degeri' = '1.0000', yeni_veri->>'kur_degeri' = '1.5000'
-- Gerçek Çıktı: (siparisler, 2, UPDATE, 1, 1.0000, 1.5000)  — eski ve yeni satır JSONB olarak saklandı
SELECT tablo_adi, kayit_id, islem, kullanici_id,
       eski_veri ->> 'kur_degeri' AS eski_kur,
       yeni_veri ->> 'kur_degeri' AS yeni_kur
  FROM Sistem_Loglari
 WHERE tablo_adi = 'siparisler'
 ORDER BY log_id DESC
 LIMIT 1;

ROLLBACK;
