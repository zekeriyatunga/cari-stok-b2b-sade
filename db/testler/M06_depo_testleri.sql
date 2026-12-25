-- Modül M6 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Bugra
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M06_depo_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Bu-02): Hareket_Tipleri için geçersiz yon değeri (0) ekleme
-- INSERT INTO Hareket_Tipleri (kod, ad, yon) VALUES ('GECERSIZ_YON', 'Geçersiz Yön Denemesi', 0);
-- Hata Mesajı: ERROR: new row for relation "hareket_tipleri" violates check constraint "chk_hareket_tipleri_yon"
-- Detay: Failing row contains (11, GECERSIZ_YON, Geçersiz Yön Denemesi, 0).
-- Tetiklenen Kısıt: chk_hareket_tipleri_yon (CHECK yon IN (-1, 1) kısıtı)

-- Deneme 2 (Bu-02): Hareket_Tipleri için aynı kod değerini ikinci kez ekleme
-- INSERT INTO Hareket_Tipleri (kod, ad, yon) VALUES ('ALIS_GIRIS', 'Mükerrer Hareket Tipi', 1);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "hareket_tipleri_kod_key"
-- Detay: Key (kod)=(ALIS_GIRIS) already exists.
-- Tetiklenen Kısıt: hareket_tipleri_kod_key (UNIQUE kısıtı)

-- Deneme 3 (Bu-03): Depolar için geçersiz depo_tipi ekleme
-- INSERT INTO Depolar (sube_id, kod, ad, depo_tipi) VALUES ((SELECT sube_id FROM Isletme_Subeleri ORDER BY sube_id LIMIT 1), 'DEP-HATA-1', 'Geçersiz Tip Depo', 'GECERSIZ');
-- Hata Mesajı: ERROR: new row for relation "depolar" violates check constraint "chk_depolar_tip"
-- Detay: Failing row contains (3, 1, DEP-HATA-1, Geçersiz Tip Depo, GECERSIZ, null, null).
-- Tetiklenen Kısıt: chk_depolar_tip (CHECK depo_tipi IN (...) kısıtı)

-- Deneme 4 (Bu-03): Depolar için minimum sıcaklığı maksimum sıcaklıktan büyük/eşit girme
-- INSERT INTO Depolar (sube_id, kod, ad, depo_tipi, min_sicaklik_c, max_sicaklik_c) VALUES ((SELECT sube_id FROM Isletme_Subeleri ORDER BY sube_id LIMIT 1), 'DEP-HATA-2', 'Hatalı Sıcaklık Depo', 'SOGUK', 10.00, 5.00);
-- Hata Mesajı: ERROR: new row for relation "depolar" violates check constraint "chk_depolar_sicaklik"
-- Detay: Failing row contains (4, 1, DEP-HATA-2, Hatalı Sıcaklık Depo, SOGUK, 10.00, 5.00).
-- Tetiklenen Kısıt: chk_depolar_sicaklik (CHECK min_sicaklik_c < max_sicaklik_c kısıtı)

-- Deneme 5 (Bu-03): Depolar için var olmayan sube_id ile kayıt ekleme
-- INSERT INTO Depolar (sube_id, kod, ad, depo_tipi) VALUES (99999, 'DEP-HATA-3', 'Olmayan Şube Depo', 'ANA');
-- Hata Mesajı: ERROR: insert or update on table "depolar" violates foreign key constraint "depolar_sube_id_fkey"
-- Detay: Key (sube_id)=(99999) is not present in table "isletme_subeleri".
-- Tetiklenen Kısıt: depolar_sube_id_fkey (FOREIGN KEY kısıtı)

-- Deneme 6 (Bu-03): Depo_Bolgeleri için aynı depoda aynı bölge kodunu ikinci kez ekleme
-- INSERT INTO Depo_Bolgeleri (depo_id, kod, bolge_tipi) VALUES ((SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'RAF-A', 'RAF');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_depo_bolgeleri_depo_kod"
-- Detay: Key (depo_id, kod)=(1, RAF-A) already exists.
-- Tetiklenen Kısıt: uq_depo_bolgeleri_depo_kod (UNIQUE(depo_id, kod) tablo kısıtı)

-- Deneme 7 (Bu-03): Depo_Bolgeleri için geçersiz bolge_tipi ekleme
-- INSERT INTO Depo_Bolgeleri (depo_id, kod, bolge_tipi) VALUES ((SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'HATA-01', 'GECERSIZ');
-- Hata Mesajı: ERROR: new row for relation "depo_bolgeleri" violates check constraint "chk_depo_bolgeleri_tip"
-- Detay: Failing row contains (6, 1, HATA-01, GECERSIZ).
-- Tetiklenen Kısıt: chk_depo_bolgeleri_tip (CHECK bolge_tipi IN (...) kısıtı)

-- Deneme 8 (Bu-04): Depo_Lokasyonlari için aynı bölgede aynı raf adresini ikinci kez ekleme
-- INSERT INTO Depo_Lokasyonlari (bolge_id, koridor, raf, kat, goz, barkod) VALUES ((SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-MRK-01' AND b.kod = 'RAF-A'), 'A', '01', '01', '01', 'LOC-HATA-ADRES');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_depo_lokasyonlari_adres"
-- Detay: Key (bolge_id, koridor, raf, kat, goz)=(2, A, 01, 01, 01) already exists.
-- Tetiklenen Kısıt: uq_depo_lokasyonlari_adres (UNIQUE(bolge_id, koridor, raf, kat, goz) tablo kısıtı)

-- Deneme 9 (Bu-04): Depo_Lokasyonlari için aynı barkodu ikinci kez ekleme
-- INSERT INTO Depo_Lokasyonlari (bolge_id, koridor, raf, kat, goz, barkod) VALUES ((SELECT b.bolge_id FROM Depo_Bolgeleri b JOIN Depolar d ON d.depo_id = b.depo_id WHERE d.kod = 'DEP-MRK-01' AND b.kod = 'RAF-A'), 'A', '99', '99', '99', 'LOC-MRK-A010101');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "depo_lokasyonlari_barkod_key"
-- Detay: Key (barkod)=(LOC-MRK-A010101) already exists.
-- Tetiklenen Kısıt: depo_lokasyonlari_barkod_key (UNIQUE kısıtı)

-- Deneme 10 (Bu-05): Parti_Lotlar için aynı üründe aynı lot numarasını ikinci kez ekleme
-- INSERT INTO Parti_Lotlar (varyant_id, lot_no) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), 'LOT-2026-001');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_parti_lotlar_varyant_lot"
-- Detay: Key (varyant_id, lot_no)=(1, LOT-2026-001) already exists.
-- Tetiklenen Kısıt: uq_parti_lotlar_varyant_lot (UNIQUE(varyant_id, lot_no) tablo kısıtı)

-- Deneme 11 (Bu-05): Parti_Lotlar için son kullanma tarihini üretim tarihinden önce girme
-- INSERT INTO Parti_Lotlar (varyant_id, lot_no, uretim_tarihi, son_kullanma_tarihi) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), 'LOT-HATA-TARIH', '2026-06-01', '2026-05-01');
-- Hata Mesajı: ERROR: new row for relation "parti_lotlar" violates check constraint "chk_parti_lotlar_tarih"
-- Detay: Failing row contains (5, 1, null, LOT-HATA-TARIH, 2026-06-01, 2026-05-01, KARANTINA).
-- Tetiklenen Kısıt: chk_parti_lotlar_tarih (CHECK son_kullanma_tarihi > uretim_tarihi kısıtı)

-- Deneme 12 (Bu-05): Parti_Lotlar için geçersiz kalite_durumu girme
-- INSERT INTO Parti_Lotlar (varyant_id, lot_no, kalite_durumu) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), 'LOT-HATA-KALITE', 'BEKLEMEDE');
-- Hata Mesajı: ERROR: new row for relation "parti_lotlar" violates check constraint "chk_parti_lotlar_kalite"
-- Detay: Failing row contains (6, 1, null, LOT-HATA-KALITE, null, null, BEKLEMEDE).
-- Tetiklenen Kısıt: chk_parti_lotlar_kalite (CHECK kalite_durumu IN ('KARANTINA', 'ONAYLI', 'RED') kısıtı)

-- Deneme 13 (Bu-07): Stok_Bakiyeleri için rezerve miktarı fiziksel miktarı aşan kayıt ekleme
-- INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar, rezerve_miktar) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 2 LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), NULL, 10.000, 15.000);
-- Hata Mesajı: ERROR: new row for relation "stok_bakiyeleri" violates check constraint "chk_stok_bakiyeleri_rezerve_fiziksel"
-- Detay: Failing row contains (4, 3, 1, null, 10.000, 15.000, -5.000).
-- Tetiklenen Kısıt: chk_stok_bakiyeleri_rezerve_fiziksel (CHECK rezerve_miktar <= fiziksel_miktar kısıtı)

-- Deneme 14 (Bu-07): Stok_Bakiyeleri için aynı ürün-lokasyon-lotsuz kombinasyonunu ikinci kez ekleme
-- INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar, rezerve_miktar) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 3 LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), NULL, 20.000, 0.000);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_stok_bakiyeleri_varyant_lokasyon_lot"
-- Detay: Key (varyant_id, lokasyon_id, lot_id)=(4, 3, null) already exists.
-- Tetiklenen Kısıt: uq_stok_bakiyeleri_varyant_lokasyon_lot (UNIQUE NULLS NOT DISTINCT kısıtı)

-- Deneme 15 (Bu-07): Stok_Bakiyeleri için kullanilabilir_miktar sütununa elle değer yazma
-- INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar) VALUES ((SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id OFFSET 2 LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), NULL, 50.000, 10.000, 40.000);
-- Hata Mesajı: ERROR: cannot insert a non-DEFAULT value into column "kullanilabilir_miktar"
-- Detay: Column "kullanilabilir_miktar" is a generated column.
-- Tetiklenen Kısıt: GENERATED ALWAYS AS (fiziksel_miktar - rezerve_miktar) STORED tanımı

-- --- Tur 5 Test Senaryoları (Bu-09 ve Bu-14) ---

-- Deneme 16 (Bu-09): Bakiyeden fazla çıkış hareketi ekleme (trg_stok_hareket_bakiye -> chk_stok_bakiyeleri_fiziksel)
-- BEGIN;
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, sayim_detay_id, kullanici_id)
-- VALUES (
--     (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_EKSIK'),
--     (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'),
--     (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'),
--     NULL, 99999.000,
--     (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE l.barkod = 'LOC-MRK-A010201' LIMIT 1),
--     (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin')
-- );
-- ROLLBACK;
-- Hata Mesajı: ERROR:  new row for relation "stok_bakiyeleri" violates check constraint "chk_stok_bakiyeleri_fiziksel"
-- Detay: DETAIL:  Failing row contains (2, 4, 3, null, -99959.000, 0.000, -99959.000).
-- Tetiklenen Kısıt: chk_stok_bakiyeleri_fiziksel (CHECK fiziksel_miktar >= 0), trg_stok_hareket_bakiye üzerinden

-- Kontrol 1 (Bu-14): vw_depo_stok görünümü depo ve varyant bazlı özet (TRF-2027-0002 ile 195 adet eldiven M merkeze geçti)
-- SELECT depo_kodu, sku, fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar FROM vw_depo_stok ORDER BY depo_kodu, sku;
-- Sonuç: (DEP-MRK-01, ELD-NTR-001-M, 195.000, 0.000, 195.000); (DEP-MRK-01, ELD-NTR-001-S, 1150.000, 0.000, 1150.000); (DEP-MRK-01, TRM-DIJ-01-STD, 40.000, 0.000, 40.000); (DEP-SOG-01, ELD-NTR-001-M, 595.000, 0.000, 595.000)

-- Kontrol 2 (Bu-14): vw_fefo_envanter görünümü yalnız ONAYLI ve kullanılabilir > 0 lotları SKT sırasıyla döndürür
-- SELECT depo_kodu, lokasyon_barkod, sku, lot_no, son_kullanma_tarihi, kullanilabilir_miktar FROM vw_fefo_envanter;
-- Sonuç: (DEP-MRK-01, LOC-MRK-A010101, ELD-NTR-001-S, LOT-2026-001, 2028-01-10, 1150.000)
