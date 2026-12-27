-- Tur 6 (Yo-20): Finans prosedürleri ve rapor görünümü testleri
-- Sahibi: Yoldas
-- Ön koşul: db/sifirla.sql, db/kur.sql ve db/ornek_veri_yukle.sql (13 örnek veri dosyası) yüklenmiş olmalı.
-- Çalıştırma: psql -d cari_stok -f db/testler/Yo_finans_testleri.sql
--
-- Hata beklenen denemeler (1-4) kendi BEGIN ... ROLLBACK bloğundadır; bu bölümde ON_ERROR_STOP kapalı olduğu
-- için bir denemenin hatası dosyayı durdurmaz. 5. ve 6. bölümler hata vermemeli, orada ON_ERROR_STOP açıktır.
-- Her blok ROLLBACK ile bittiği için örnek veri değişmez; dosya tekrar çalıştırılabilir.
-- Gerçek çıktılar temiz kurulumda çalıştırılıp kopyalandı.

\set ON_ERROR_STOP off

-- ============================================================================
-- 1. Aynı irsaliyeden ikinci kez fatura kesme (sp_irsaliyelerden_fatura_kes)
-- ============================================================================
-- Deneme 1: IRS-2027-000001'in faturalanmamış kalemi (50 adet mal fazlası) önce faturalanır,
--           ikinci çağrıda faturalanacak kalem kalmamıştır.
BEGIN;
SELECT irsaliye_id AS irs1 FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001' \gset
CALL sp_irsaliyelerden_fatura_kes(ARRAY[:irs1], '2027-01-25', 30, NULL);
CALL sp_irsaliyelerden_fatura_kes(ARRAY[:irs1], '2027-01-25', 30, NULL);
ROLLBACK;
-- Gerçek çıktı: ilk çağrı TASLAK fatura üretir (p_fatura_id döner); ikinci çağrı:
-- ERROR:  İrsaliyelerde faturalanacak kalem kalmamış ({1})
-- Kalan miktar = teslim alınan − iptal edilmemiş faturalardaki toplam; aynı miktar iki kez faturalanamaz.

-- ============================================================================
-- 2. Farklı taraflı irsaliyelerin tek faturada birleştirilmesi
-- ============================================================================
-- Deneme 2: SEVK (Anadolu → Marmara) ile IADE (Marmara → Anadolu) irsaliyesi aynı faturaya konmak isteniyor.
--           İade irsaliyesi önce onaylanır ki ret "onaylı değil" yüzünden değil taraf farkı yüzünden gelsin.
BEGIN;
UPDATE Irsaliyeler SET durum = 'ONAYLANDI' WHERE irsaliye_no = 'IRS-2027-000002';
SELECT (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001') AS irs1,
       (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000002') AS irs2 \gset
CALL sp_irsaliyelerden_fatura_kes(ARRAY[:irs1, :irs2], '2027-02-05', 30, NULL);
ROLLBACK;
-- Gerçek çıktı: ERROR:  İrsaliyeler tek faturada birleştirilemez: gönderen, alıcı ve irsaliye tipi aynı olmalı

-- ============================================================================
-- 3. Ödemeden fazla fatura kapatma (sp_odeme_kaydet)
-- ============================================================================
-- Deneme 3: 100 TL'lik ödemeyle FTR2026000001'den 200 TL kapatılmak isteniyor.
BEGIN;
SELECT (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT') AS havale,
       (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY') AS try_id,
       (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001') AS ftr1 \gset
CALL sp_odeme_kaydet(2, 1, :havale, :try_id, 100, '2027-02-01', ARRAY[:ftr1], ARRAY[200]::NUMERIC[]);
ROLLBACK;
-- Gerçek çıktı: ERROR:  Kapatma toplamı (200) ödeme tutarını (100) aşamaz

-- ============================================================================
-- 4. Para birimi uyuşmazlığı (sp_odeme_kaydet)
-- ============================================================================
-- Deneme 4: USD ödemeyle TRY faturası (FTR2026000001) kapatılmak isteniyor.
BEGIN;
SELECT (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT') AS havale,
       (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD') AS usd_id,
       (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001') AS ftr1 \gset
CALL sp_odeme_kaydet(2, 1, :havale, :usd_id, 100, '2026-12-01', ARRAY[:ftr1], ARRAY[100]::NUMERIC[]);
ROLLBACK;
-- Gerçek çıktı: ERROR:  Fatura (fatura_id=1) kapatılamaz: onaylı bir fatura olmalı ve para birimi ödemeyle aynı olmalı

\set ON_ERROR_STOP on

-- ============================================================================
-- 5. vw_ortalama_maliyet: elle hesap ile görünüm karşılaştırması
-- ============================================================================
-- ELD-NTR-001-S (Anadolu Tedarik): açılış sayımında 1700 adet × 9.80 TL giriş var.
-- Aynı ürüne 300 adet × 11.00 TL ikinci bir giriş yapılır (sp_stok_hareketi_yaz).
-- Elle hesap (ağırlıklı ortalama = Σ(miktar × maliyet) / Σ miktar):
--     (1700 × 9.80 + 300 × 11.00) / (1700 + 300) = (16660 + 3300) / 2000 = 19960 / 2000 = 9.98
-- Çıkışlar (SATIS_CIKIS) ve transfer girişleri ortalamaya girmez; yalnızca maliyetli girişler sayılır.
BEGIN;
SET LOCAL app.kullanici_id = '1';
DO $$
DECLARE
    v_lok     INT := (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101');
    v_varyant INT := (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S');
    v_lot     INT := (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001');
    v_hareket BIGINT;
BEGIN
    CALL sp_stok_hareketi_yaz(v_lok, v_varyant, v_lot, 'GIRIS', 300, 11.00, v_hareket);
END $$;
SELECT sku, giris_miktari, ortalama_maliyet FROM vw_ortalama_maliyet WHERE sku = 'ELD-NTR-001-S';
ROLLBACK;
-- Gerçek çıktı: ELD-NTR-001-S | 2000.000 | 9.9800   (elle hesapla aynı: 9.98)

-- ============================================================================
-- 6. mv_satis_karlilik örnek veriden sonra dolu gelmeli
-- ============================================================================
-- M13_finans_veri.sql sonunda REFRESH MATERIALIZED VIEW mv_satis_karlilik çalışır.
SELECT count(*) AS satir FROM mv_satis_karlilik;
-- Gerçek çıktı: 1   (kurulumdan sonra REFRESH yapılmadan önce 0 idi)
