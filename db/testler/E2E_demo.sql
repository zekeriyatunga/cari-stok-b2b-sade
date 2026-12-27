-- Uçtan uca demo: tekliften ödeme kapatmaya (Tur 6 · Zk-10)
-- Sahibi: Zekeriya
--
-- Ön koşul: temiz kurulum. Sırasıyla db/sifirla.sql, db/kur.sql ve db/02_ornek_veri/ altındaki 13 dosya
--           (M01 … M14, ada göre sırayla) hatasız yüklenmiş olmalı.
-- Çalıştırma (repo kökünden):
--     psql -d cari_stok -f db/testler/E2E_demo.sql
--
-- Akış: Anadolu Tedarik (satıcı) Marmara Sağlık'a (alıcı) 300 adet nitril eldiven satar.
--   1. Teklif (KABUL)                       5. Fatura kesme (sp_irsaliyelerden_fatura_kes)
--   2. Tekliften sipariş (sp_tekliften_...) 6. Fatura onayı → cari kayıt (trg_fatura_onay_cari)
--   3. Sipariş onayı → FEFO rezervasyon      7. Ödeme ve fatura kapatma (sp_odeme_kaydet)
--   4. İrsaliye → stok çıkışı                8. Son durum: stok, cari, kapatma
-- Arada dört "kural reddediyor" anı var (R1–R4). Bunlar bilerek ERROR verir; betik durmadan devam eder.
--
-- Bütün betik tek transaction'dadır ve sonda ROLLBACK edilir: veritabanı örnek veri hâline döner,
-- demo istenildiği kadar tekrar çalıştırılabilir. Kalıcı olsun istenirse en alttaki ROLLBACK, COMMIT yapılır.
-- ON_ERROR_ROLLBACK: hata veren tek komut geri alınır, transaction'ın kalanı korunur.
-- Beklenen sonuçlar temiz kurulumda gerçek çıktıdan kopyalandı.

\set ON_ERROR_STOP on
\set ON_ERROR_ROLLBACK on
\pset footer off

BEGIN;

-- İşlemi yapan kullanıcı (tetikleyiciler tarihçe ve stok hareketine bunu yazar)
SELECT set_config('app.kullanici_id',
       (SELECT kullanici_id::TEXT FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), true) AS kullanici_id;

-- Başlangıç: S beden eldivenin satıcı deposundaki durumu
SELECT depo_kodu, sku, fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar
  FROM vw_depo_stok WHERE sku = 'ELD-NTR-001-S';
-- Beklenen: DEP-MRK-01 | ELD-NTR-001-S | 1150.000 | 0.000 | 1150.000


-- ============================================================
-- 1. Teklif: 300 adet, 12.00 TL, %5 iskonto, %10 KDV (ürünün vergisi KDV10)
-- ============================================================
INSERT INTO Teklifler (alici_isletme_id, satici_isletme_id, para_birimi_id, teklif_no, revizyon_no,
                       kur_degeri, gecerlilik_bitis, odeme_vadesi_gun, genel_toplam, durum)
VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
        (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
        (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
        'TKL-DEMO-0001', 1, 1, '2027-04-30', 30, 0, 'TASLAK')
RETURNING teklif_id \gset

INSERT INTO Teklif_Detaylari (teklif_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani, teslim_suresi_gun)
VALUES (:teklif_id,
        (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'),
        (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
        300, 12.00, 5.00, 10.00, 5);

UPDATE Teklifler SET durum = 'GONDERILDI' WHERE teklif_id = :teklif_id;
UPDATE Teklifler SET durum = 'KABUL'      WHERE teklif_id = :teklif_id;

SELECT teklif_no, revizyon_no, durum, genel_toplam FROM Teklifler WHERE teklif_id = :teklif_id;
-- Beklenen: TKL-DEMO-0001 | 1 | KABUL | 3762.00   (300 x 12 x 0,95 x 1,10; trg_belge_toplam hesapladı)


-- ============================================================
-- 2. Tekliften sipariş: sp_tekliften_siparis_olustur
-- ============================================================
CALL sp_tekliften_siparis_olustur(:teklif_id, NULL) \gset
\set siparis_id :p_siparis_id

SELECT s.siparis_no, d.kod AS durum, s.genel_toplam, t.durum AS teklif_durumu
  FROM Siparisler s
  JOIN Siparis_Durumlari d ON d.durum_id = s.durum_id
  JOIN Teklifler t ON t.teklif_id = s.teklif_id
 WHERE s.siparis_id = :siparis_id;
-- Beklenen: SIP-<yıl>-T<teklif kimliği> | TASLAK | 3762.00 | SIPARIS   (teklif ikinci kez siparişe çevrilemez)


-- ============================================================
-- 3. Sipariş onayı: risk kontrolü + FEFO rezervasyon
--    trg_siparis_onay_risk (BEFORE) limiti, trg_siparis_onay (AFTER) stoğu ayırır.
-- ============================================================
UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAY_BEKLIYOR') WHERE siparis_id = :siparis_id;
UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAYLANDI')     WHERE siparis_id = :siparis_id;

SELECT l.barkod, pl.lot_no, r.miktar, r.durum
  FROM Stok_Rezervasyonlari r
  JOIN Siparis_Detaylari sd ON sd.siparis_detay_id = r.siparis_detay_id
  JOIN Depo_Lokasyonlari l ON l.lokasyon_id = r.lokasyon_id
  LEFT JOIN Parti_Lotlar pl ON pl.lot_id = r.lot_id
 WHERE sd.siparis_id = :siparis_id;
-- Beklenen: LOC-MRK-A010101 | LOT-2026-001 | 300.000 | AKTIF

SELECT depo_kodu, fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar
  FROM vw_depo_stok WHERE sku = 'ELD-NTR-001-S';
-- Beklenen: DEP-MRK-01 | 1150.000 | 300.000 | 850.000   (fiziksel değişmez, kullanılabilir düşer)

SELECT eski.kod AS eski, yeni.kod AS yeni
  FROM Siparis_Durum_Tarihcesi t
  LEFT JOIN Siparis_Durumlari eski ON eski.durum_id = t.eski_durum_id
  JOIN Siparis_Durumlari yeni ON yeni.durum_id = t.yeni_durum_id
 WHERE t.siparis_id = :siparis_id ORDER BY t.tarihce_id;
-- Beklenen: TASLAK → ONAY_BEKLIYOR, ONAY_BEKLIYOR → ONAYLANDI   (trg_siparis_durum_tarihce)


-- ------------------------------------------------------------
-- R1. KURAL REDDEDİYOR — aynı stok iki müşteriye satılamaz
--     SIP-2027-0002 (1000 adet) onaylanmak isteniyor; kullanılabilir yalnızca 850.
-- ------------------------------------------------------------
\set ON_ERROR_STOP off
UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAYLANDI')
 WHERE siparis_no = 'SIP-2027-0002';
\set ON_ERROR_STOP on
-- Hata: ERROR:  Sipariş (SIP-2027-0002) onaylanamaz: ELD-NTR-001-S için yeterli stok yok (istenen 1000.000, eksik 150.000)
-- İpucu: Yalnızca ONAYLI, son kullanma tarihi geçmemiş lotlar rezerve edilir.
-- Onay da dahil hiçbir şey yazılmaz; sipariş TASLAK kalır.


-- ------------------------------------------------------------
-- R2. KURAL REDDEDİYOR — kredi limiti aşımı
--     Müşterinin limiti 20.000 TL'ye düşürülür (trg_audit_log bunu Sistem_Loglari'na yazar),
--     ardından aynı sipariş yeniden onaylanmak istenir. Savepoint'e dönülünce limit eski hâline gelir.
-- ------------------------------------------------------------
SAVEPOINT r2;
UPDATE Cari_Risk_Limitleri SET acik_hesap_limiti = 20000, cek_senet_limiti = 0
 WHERE alacakli_isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890')
   AND borclu_isletme_id   = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210');
\set ON_ERROR_STOP off
UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAYLANDI')
 WHERE siparis_no = 'SIP-2027-0002';
\set ON_ERROR_STOP on
-- Hata: ERROR:  Sipariş (SIP-2027-0002) onaylanamaz: cari risk limiti aşılıyor (bakiye 29650.00, sipariş 13800.00, limit 20000.00)
-- (Örnek verideki asıl limit 400.000 TL; R1'deki ret stok yüzündendi, burada stoğa gelmeden limit reddediyor.)
ROLLBACK TO SAVEPOINT r2;


-- ============================================================
-- 4. İrsaliye: sevk kalemi eklenince stok çıkışı
--    trg_sevk_uygunluk (BEFORE) lot ve miktarı denetler; trg_irsaliye_stok (AFTER) SATIS_CIKIS yazar,
--    rezervasyonu SEVK yapar; trg_stok_hareket_bakiye bakiyeyi düşer.
-- ============================================================
INSERT INTO Irsaliyeler (irsaliye_no, irsaliye_tipi, gonderen_isletme_id, alici_isletme_id, teslimat_adres_id, sevk_tarihi, durum)
VALUES ('IRS-DEMO-000001', 'SEVK',
        (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
        (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
        (SELECT teslimat_adres_id FROM Siparisler WHERE siparis_id = :siparis_id),
        '2027-03-10 09:00:00+03', 'ONAYLANDI')
RETURNING irsaliye_id \gset

INSERT INTO Irsaliye_Detaylari (irsaliye_id, siparis_detay_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id, teslim_alinan_miktar)
SELECT :irsaliye_id, sd.siparis_detay_id, sd.varyant_id,
       (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'),
       sd.birim_id, 300,
       (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'),
       300
  FROM Siparis_Detaylari sd WHERE sd.siparis_id = :siparis_id;

SELECT ht.kod, h.miktar, l.barkod
  FROM Stok_Hareketleri h
  JOIN Hareket_Tipleri ht ON ht.hareket_tipi_id = h.hareket_tipi_id
  JOIN Depo_Lokasyonlari l ON l.lokasyon_id = h.lokasyon_id
 WHERE h.irsaliye_detay_id IN (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari WHERE irsaliye_id = :irsaliye_id);
-- Beklenen: SATIS_CIKIS | 300.000 | LOC-MRK-A010101

SELECT depo_kodu, fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar
  FROM vw_depo_stok WHERE sku = 'ELD-NTR-001-S';
-- Beklenen: DEP-MRK-01 | 850.000 | 0.000 | 850.000   (rezervasyon SEVK oldu, fiziksel 300 düştü)

SELECT siparis_miktari, sevk_edilen_miktar, kalan_miktar FROM vw_siparis_sevk_durumu WHERE siparis_id = :siparis_id;
-- Beklenen: 300.000 | 300.000 | 0.000


-- ------------------------------------------------------------
-- R3. KURAL REDDEDİYOR — karantinadaki lotun sevki
--     LOT-2026-002 (M beden, KARANTINA) aynı irsaliyeye eklenmek isteniyor.
-- ------------------------------------------------------------
\set ON_ERROR_STOP off
INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
VALUES (:irsaliye_id,
        (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'),
        (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'),
        (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
        10,
        (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'));
\set ON_ERROR_STOP on
-- Hata: ERROR:  Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=LOT-2026-002, durum=KARANTINA).


-- ============================================================
-- 5. Fatura kesme: sp_irsaliyelerden_fatura_kes
--    Faturalanmamış miktardan TASLAK fatura; fiyat fn_efektif_birim_fiyat, KDV fn_gecerli_vergi_orani ile.
-- ============================================================
CALL sp_irsaliyelerden_fatura_kes(ARRAY[:irsaliye_id], '2027-03-12', 30, NULL) \gset
\set fatura_id :p_fatura_id

SELECT f.fatura_tipi, f.durum, f.kesim_tarihi, f.vade_tarihi, f.genel_toplam
  FROM Faturalar f WHERE f.fatura_id = :fatura_id;
-- Beklenen: SATIS | TASLAK | 2027-03-12 | 2027-04-11 | 4290.00
-- Not: Fatura fiyatı siparişten değil fn_efektif_birim_fiyat'tan gelir: liste fiyatı 13.00 x 300 x 1,10 = 4290.00.
--      Sipariş 12.00 ve %5 iskontoyla 3762.00 idi; müşteriye özel fiyat tanımlı olmadığı için fark çıkar.

SELECT count(*) AS cari_kayit FROM Cari_Hareketler WHERE fatura_id = :fatura_id;
-- Beklenen: 0   (taslak fatura cariye yazılmaz)


-- ============================================================
-- 6. Fatura onayı → tek cari kayıt (trg_fatura_onay_cari)
-- ============================================================
UPDATE Faturalar SET durum = 'ONAYLANDI' WHERE fatura_id = :fatura_id;

SELECT alacakli_isletme_id, borclu_isletme_id, borc_tutari, alacak_tutari, ters_kayit_mi, vade_tarihi
  FROM Cari_Hareketler WHERE fatura_id = :fatura_id;
-- Beklenen: 1 | 2 | 4290.00 | 0.00 | f | 2027-04-11   (alıcı satıcıya borçlandı)
-- Bir fatura cariye en fazla iki kez yazılır: onayda bir kayıt, iptalde bir ters kayıt.
-- Bunu Cari_Hareketler üzerindeki UNIQUE (fatura_id, ters_kayit_mi) kısıtı garanti eder.


-- ============================================================
-- 7. Ödeme ve fatura kapatma: sp_odeme_kaydet
--    Marmara, faturanın tamamını havaleyle öder; ödeme ve kapatma tek transaction'da yazılır.
-- ============================================================
-- CALL argümanında alt sorgu kullanılamadığı için kimlikler önce psql değişkenlerine alınır
SELECT (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210') AS odeyen_id,
       (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890') AS alan_id,
       (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT') AS yontem_id,
       (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY') AS try_id,
       (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR120006200000112345678901') AS odeyen_hesap_id,
       (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR330006100519786457841326') AS alan_hesap_id,
       genel_toplam AS fatura_tutari
  FROM Faturalar WHERE fatura_id = :fatura_id \gset

CALL sp_odeme_kaydet(:odeyen_id, :alan_id, :yontem_id, :try_id,
                     :fatura_tutari, '2027-03-20',
                     ARRAY[:fatura_id], ARRAY[:fatura_tutari]::NUMERIC[],
                     NULL, :odeyen_hesap_id, NULL, :alan_hesap_id,
                     NULL, 'DKT-DEMO-0001', NULL) \gset
\set odeme_id :p_odeme_id

SELECT o.tutar, o.durum, k.tutar AS kapatilan
  FROM Odemeler o JOIN Odeme_Kapatmalari k ON k.odeme_id = o.odeme_id
 WHERE o.odeme_id = :odeme_id;
-- Beklenen: 4290.00 | ONAYLANDI | 4290.00

SELECT fatura_no, genel_toplam, odenen_tutar, kalan_tutar, odeme_durumu FROM vw_fatura_odeme_durumu WHERE fatura_id = :fatura_id;
-- Beklenen: FTR<yıl><sıra> | 4290.00 | 4290.00 | 0.00 | ODENDI


-- ------------------------------------------------------------
-- R4. KURAL REDDEDİYOR — ödemeden fazla fatura kapatma
--     Tamamı kullanılmış ödemeyle örnek verideki FTR2026000001 faturası da kapatılmak isteniyor.
--     Prosedür atlanıp doğrudan tabloya yazılsa bile trg_odeme_kapatma_kontrol reddeder.
-- ------------------------------------------------------------
\set ON_ERROR_STOP off
INSERT INTO Odeme_Kapatmalari (odeme_id, fatura_id, tutar)
VALUES (:odeme_id, (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'), 100.00);
\set ON_ERROR_STOP on
-- Hata: ERROR:  Ödeme tutarı aşıldı: Kapatma toplamı (4390.00) ödeme tutarını (4290.00) geçemez.


-- ============================================================
-- 8. Son durum
-- ============================================================
-- Cari: fatura borcu ve ödeme alacağı birbirini kapattı, bakiye demo öncesiyle aynı.
SELECT bakiye FROM vw_cari_bakiye
 WHERE alacakli_isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890')
   AND borclu_isletme_id   = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210');
-- Beklenen: 29650.00   (demo öncesiyle aynı: +4290 borç, -4290 ödeme)

-- Stok: bakiye tablosu hareketlerin toplamıyla birebir tutar (bakiye yalnızca hareketten türer).
SELECT b.fiziksel_miktar AS bakiye,
       (SELECT sum(h.miktar * ht.yon) FROM Stok_Hareketleri h JOIN Hareket_Tipleri ht ON ht.hareket_tipi_id = h.hareket_tipi_id
         WHERE h.varyant_id = b.varyant_id AND h.lokasyon_id = b.lokasyon_id AND h.lot_id IS NOT DISTINCT FROM b.lot_id) AS hareket_toplami
  FROM Stok_Bakiyeleri b
 WHERE b.varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S');
-- Beklenen: 850.000 | 850.000

ROLLBACK;
