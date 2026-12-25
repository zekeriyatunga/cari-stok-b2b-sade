-- Modül M11 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M04 verileri, M06_depo_veri.sql ve M11_depo_islem_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Yo-12): Kaynak ve hedef deposu aynı olan transfer ekleme
-- INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, durum) VALUES ('TRF-HATA-1', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'TALEP');
-- Hata Mesajı: ERROR: new row for relation "depo_transferleri" violates check constraint "chk_depo_transferleri_kaynak_hedef"
-- Detay: Failing row contains (3, TRF-HATA-1, 1, 1, 1, null, TALEP, 2026-12-14 21:49:02.436327+03).
-- Tetiklenen Kısıt: chk_depo_transferleri_kaynak_hedef (CHECK kaynak_depo_id <> hedef_depo_id kısıtı)

-- Deneme 2 (Yo-12): Listede olmayan durum (BEKLIYOR) ile transfer ekleme
-- INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, durum) VALUES ('TRF-HATA-2', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'BEKLIYOR');
-- Hata Mesajı: ERROR: new row for relation "depo_transferleri" violates check constraint "chk_depo_transferleri_durum"
-- Detay: Failing row contains (4, TRF-HATA-2, 1, 2, 1, null, BEKLIYOR, 2026-12-14 21:49:02.438508+03).
-- Tetiklenen Kısıt: chk_depo_transferleri_durum (CHECK durum IN ('TALEP','ONAY','YOLDA','TAMAM','IPTAL') kısıtı)

-- Deneme 3 (Yo-12): Aynı transfer_no (TRF-2027-0001) ile ikinci transfer ekleme
-- INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, durum) VALUES ('TRF-2027-0001', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-SOG-01'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'TALEP');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "depo_transferleri_transfer_no_key"
-- Detay: Key (transfer_no)=(TRF-2027-0001) already exists.
-- Tetiklenen Kısıt: depo_transferleri_transfer_no_key (UNIQUE kısıtı)

-- Deneme 4 (Yo-12): Listede olmayan sayim_tipi (YILLIK) ile sayım ekleme
-- INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES ('SAY-HATA-1', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'YILLIK', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-02-01 08:00:00+03', 'ACIK');
-- Hata Mesajı: ERROR: new row for relation "stok_sayimlari" violates check constraint "chk_stok_sayimlari_tip"
-- Detay: Failing row contains (3, SAY-HATA-1, 1, YILLIK, 1, 2027-02-01 08:00:00+03, ACIK).
-- Tetiklenen Kısıt: chk_stok_sayimlari_tip (CHECK sayim_tipi IN ('ACILIS','GENEL','ROTASYON','SPOT') kısıtı)

-- Deneme 5 (Yo-12): Var olmayan depo_id ile sayım ekleme
-- INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES ('SAY-HATA-2', 999, 'SPOT', (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2027-02-01 08:00:00+03', 'ACIK');
-- Hata Mesajı: ERROR: insert or update on table "stok_sayimlari" violates foreign key constraint "stok_sayimlari_depo_id_fkey"
-- Detay: Key (depo_id)=(999) is not present in table "depolar".
-- Tetiklenen Kısıt: stok_sayimlari_depo_id_fkey (FOREIGN KEY kısıtı)

-- Deneme 6 (Yo-13): Teslim alınan miktarı gönderilenden büyük transfer kalemi ekleme
-- INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, kaynak_lokasyon_id, gonderilen_miktar, teslim_alinan_miktar) VALUES ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 10, 11);
-- Hata Mesajı: ERROR: new row for relation "transfer_detaylari" violates check constraint "chk_transfer_detaylari_teslim"
-- Detay: Failing row contains (3, 1, 3, null, 1, null, 10.000, 11.000).
-- Tetiklenen Kısıt: chk_transfer_detaylari_teslim (CHECK teslim_alinan_miktar >= 0 AND teslim_alinan_miktar <= gonderilen_miktar kısıtı)

-- Deneme 7 (Yo-13): Transfer kaleminde eldiven S varyantına başka ürünün lotunu (LOT-2026-002) bağlama
-- INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, lot_id, kaynak_lokasyon_id, gonderilen_miktar) VALUES ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), 10);
-- Hata Mesajı: ERROR: insert or update on table "transfer_detaylari" violates foreign key constraint "fk_transfer_detaylari_lot_varyant"
-- Detay: Key (lot_id, varyant_id)=(2, 1) is not present in table "parti_lotlar".
-- Tetiklenen Kısıt: fk_transfer_detaylari_lot_varyant (bileşik FOREIGN KEY (lot_id, varyant_id) → Parti_Lotlar(lot_id, varyant_id))

-- Deneme 8 (Yo-13): Aynı sayımda aynı lokasyon ve varyant için lotsuz ikinci satır (NULL lot da tekrar sayılır)
-- INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar) VALUES ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0001'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), NULL, 0, 41);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_stok_sayim_detaylari_satir"
-- Detay: Key (sayim_id, lokasyon_id, varyant_id, lot_id)=(1, 3, 4, null) already exists.
-- Tetiklenen Kısıt: uq_stok_sayim_detaylari_satir (UNIQUE NULLS NOT DISTINCT (sayim_id, lokasyon_id, varyant_id, lot_id))

-- Deneme 9 (Yo-13): Negatif sayılan miktar
-- INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, sistem_miktari, sayilan_miktar) VALUES ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 0, -3);
-- Hata Mesajı: ERROR: new row for relation "stok_sayim_detaylari" violates check constraint "chk_stok_sayim_detaylari_sayilan"
-- Detay: Failing row contains (12, 3, 4, 3, null, 0.000, -3.000, -3.000).
-- Tetiklenen Kısıt: chk_stok_sayim_detaylari_sayilan (CHECK sayilan_miktar >= 0 kısıtı)

-- Deneme 10 (Yo-13): Hesaplanan fark sütununa elle değer yazma
-- INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, sistem_miktari, sayilan_miktar, fark) VALUES ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0002'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 10, 12, 99);
-- Hata Mesajı: ERROR: cannot insert a non-DEFAULT value into column "fark"
-- Detay: Column "fark" is a generated column.
-- Tetiklenen Kısıt: fark GENERATED ALWAYS AS ... STORED (hesaplanan sütuna değer verilemez)

-- Kontrol 1 (Yo-13): Spot sayımda fark veritabanı tarafından hesaplanıyor (795 - 800)
-- SELECT sistem_miktari, sayilan_miktar, fark FROM Stok_Sayim_Detaylari WHERE sayim_id = (SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-2027-0002');
-- Sonuç: (800.000, 795.000, -5.000)

-- Deneme 11 (Yo-14): Kaynak belgesi olmayan stok hareketi ekleme
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'ALIS_GIRIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 10, (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- Hata Mesajı: ERROR: new row for relation "stok_hareketleri" violates check constraint "chk_stok_hareketleri_kaynak"
-- Detay: Failing row contains (11, 1, 3, 1, null, 10.000, null, null, null, null, 1, 2026-12-22 02:26:00.373458+03).
-- Tetiklenen Kısıt: chk_stok_hareketleri_kaynak (CHECK num_nonnulls(irsaliye_detay_id, transfer_detay_id, sayim_detay_id) = 1 kısıtı, hiçbiri dolu değil)

-- Deneme 12 (Yo-14): İki kaynak belgesi (sayım ve irsaliye) aynı anda dolu stok hareketi ekleme
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, sayim_detay_id, irsaliye_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SATIS_CIKIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), 10, (SELECT sayim_detay_id FROM Stok_Sayim_Detaylari ORDER BY sayim_detay_id LIMIT 1), (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari ORDER BY irsaliye_detay_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- Hata Mesajı: ERROR: new row for relation "stok_hareketleri" violates check constraint "chk_stok_hareketleri_kaynak"
-- Detay: Failing row contains (12, 2, 1, 2, null, 10.000, null, 1, null, 1, 1, 2026-12-22 02:26:00.374091+03).
-- Tetiklenen Kısıt: chk_stok_hareketleri_kaynak (CHECK num_nonnulls(...) = 1 kısıtı, iki belge dolu)

-- Deneme 13 (Yo-14): Negatif miktarlı hareket (çıkış eksi sayıyla değil, hareket tipiyle yazılır)
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, irsaliye_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SATIS_CIKIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), -500, (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari ORDER BY irsaliye_detay_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- Hata Mesajı: ERROR: new row for relation "stok_hareketleri" violates check constraint "chk_stok_hareketleri_miktar"
-- Detay: Failing row contains (13, 2, 1, 2, null, -500.000, null, 1, null, null, 1, 2026-12-22 02:26:00.374881+03).
-- Tetiklenen Kısıt: chk_stok_hareketleri_miktar (CHECK miktar > 0 kısıtı)

-- Deneme 14 (Yo-14): Eldiven S hareketine başka ürünün lotunu (LOT-2026-002) bağlama
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, irsaliye_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SATIS_CIKIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'), 10, (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari ORDER BY irsaliye_detay_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- Hata Mesajı: ERROR: insert or update on table "stok_hareketleri" violates foreign key constraint "fk_stok_hareketleri_lot_varyant"
-- Detay: Key (lot_id, varyant_id)=(2, 1) is not present in table "parti_lotlar".
-- Tetiklenen Kısıt: fk_stok_hareketleri_lot_varyant (bileşik FOREIGN KEY (lot_id, varyant_id) → Parti_Lotlar(lot_id, varyant_id))

-- Deneme 15 (Yo-14): Negatif birim maliyet
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, birim_maliyet, sayim_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_FAZLA'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 10, -1, (SELECT sayim_detay_id FROM Stok_Sayim_Detaylari ORDER BY sayim_detay_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- Hata Mesajı: ERROR: new row for relation "stok_hareketleri" violates check constraint "chk_stok_hareketleri_maliyet"
-- Detay: Failing row contains (15, 7, 3, 1, null, 10.000, -1.0000, null, null, 1, 1, 2026-12-22 02:26:00.376198+03).
-- Tetiklenen Kısıt: chk_stok_hareketleri_maliyet (CHECK birim_maliyet >= 0 kısıtı)

-- Kontrol 2 (Yo-14, Yo-15): Hareketlerden hesaplanan stok (miktar x yon toplamı): eldiven S 1700 - 550 (sevk) = 1150, eldiven M soğuk depoda 800 - 5 - 200 = 595 ve merkezde 195, termometre 40
-- SELECT h.varyant_id, h.lokasyon_id, SUM(h.miktar * t.yon) AS net_stok FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id GROUP BY h.varyant_id, h.lokasyon_id ORDER BY h.varyant_id, h.lokasyon_id;
-- Sonuç: (1, 2, 1150.000); (2, 3, 195.000); (2, 5, 595.000); (4, 3, 40.000)

-- Kontrol 3 (Yo-14): Hareket satırı silinmiyor ya da düzeltilmiyor; yanlış giriş ters kayıtla kapatılır (trg_defter_degistirilemez sonraki turda). Örnek: 40 adetlik girişin ters kaydı
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, sayim_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'SAYIM_EKSIK'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), 40, (SELECT sd.sayim_detay_id FROM Stok_Sayim_Detaylari sd JOIN Depo_Lokasyonlari l ON l.lokasyon_id = sd.lokasyon_id WHERE l.barkod = 'LOC-MRK-A010201'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'));
-- SELECT SUM(h.miktar * t.yon) AS net_stok FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id WHERE h.varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD');
-- Sonuç: 0.000

-- Kontrol 4 (Sade-55): Üç kaynak belgeden yalnızca biri (transfer kalemi) dolu hareket kabul ediliyor
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, transfer_detay_id, kullanici_id) VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'TRANSFER_CIKIS'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), 5, (SELECT transfer_detay_id FROM Transfer_Detaylari ORDER BY transfer_detay_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin')) RETURNING num_nonnulls(irsaliye_detay_id, transfer_detay_id, sayim_detay_id);
-- Sonuç: 1

-- sp_stok_hareketi_yaz (Zk-05): elle stok giriş/çıkışı, kaynak belgesi (SPOT sayım satırı) ile tek transaction'da yazılır
-- Not: Prosedür app.kullanici_id ister; denemeler BEGIN ... ROLLBACK içinde SET LOCAL ile çalışır.
-- Not: CALL argümanında alt sorgu kullanılamadığı için temiz kurulumdaki kimlikler yazılır:
--      lokasyon 2 = LOC-MRK-A010101, lokasyon 3 = LOC-MRK-A010201, varyant 1 = ELD-NTR-001-S,
--      varyant 4 = TRM-DIJ-01-STD, lot 1 = LOT-2026-001, kullanıcı 1 = zekeriya.admin (Anadolu), 2 = marmara.satinalma.

-- Kontrol 5 (Zk-05): Termometre rafına 10 adet giriş: sayım satırı (sistem 40, sayılan 50, fark 10) ve SAYIM_FAZLA hareketi yazılır
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_stok_hareketi_yaz(3, 4, NULL, 'GIRIS', 10, 120, NULL);
-- SELECT s.sayim_tipi, s.durum, d.sistem_miktari, d.sayilan_miktar, d.fark, t.kod, h.miktar FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id JOIN Stok_Sayim_Detaylari d ON d.sayim_detay_id = h.sayim_detay_id JOIN Stok_Sayimlari s ON s.sayim_id = d.sayim_id WHERE s.sayim_no LIKE 'MAN-%';
-- ROLLBACK;
-- Sonuç: (SPOT, ONAYLANDI, 40.000, 50.000, 10.000, SAYIM_FAZLA, 10.000)

-- Deneme 16 (Zk-05): Kullanılabilir stoktan fazla çıkış (eldiven S rafında 1150 fiziksel, rezerve yok: kullanılabilir 1150)
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_stok_hareketi_yaz(2, 1, 1, 'CIKIS', 1200, NULL, NULL);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Yetersiz stok: kullanılabilir 1150.000, çıkılmak istenen 1200
-- Tetiklenen Kısıt: sp_stok_hareketi_yaz (prosedür: çıkış kullanılabilir miktarı aşamaz)

-- Deneme 17 (Zk-05): Marmara kullanıcısının Anadolu deposuna hareket yazması
-- BEGIN;
-- SET LOCAL app.kullanici_id = '2';
-- CALL sp_stok_hareketi_yaz(3, 4, NULL, 'GIRIS', 10, NULL, NULL);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Lokasyon (lokasyon_id=3) kullanıcının işletmesine ait değil
-- Tetiklenen Kısıt: sp_stok_hareketi_yaz (prosedür: lokasyon kullanıcının işletmesine ait olmalı)

-- Deneme 18 (Zk-05): app.kullanici_id ayarlanmadan hareket yazma
-- CALL sp_stok_hareketi_yaz(3, 4, NULL, 'GIRIS', 10, NULL, NULL);
-- Hata Mesajı: ERROR:  Stok hareketi yazılamadı: app.kullanici_id ayarlanmamış
-- Tetiklenen Kısıt: sp_stok_hareketi_yaz (prosedür: işlemi yapan kullanıcı bilinmeli)

-- Deneme 19 (Zk-05): Geçersiz yön
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_stok_hareketi_yaz(3, 4, NULL, 'TRANSFER', 10, NULL, NULL);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Hareket yönü GIRIS ya da CIKIS olmalı (verilen: TRANSFER)
-- Tetiklenen Kısıt: sp_stok_hareketi_yaz (prosedür: yön GIRIS ya da CIKIS)

-- Transfer ve sayım tetikleyicileri (Yo-15)
-- Not: Hareket yazan denemeler app.kullanici_id ister, BEGIN ... ROLLBACK içinde SET LOCAL ile çalışır (1 = zekeriya.admin).

-- Kontrol 6 (Yo-15): TRF-2027-0002 yola çıkınca 200 çıkış, tamamlanınca teslim alınan 195 giriş yazıldı
-- SELECT t.kod, l.barkod, h.miktar FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = h.lokasyon_id JOIN Transfer_Detaylari d ON d.transfer_detay_id = h.transfer_detay_id WHERE d.transfer_id = (SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002') ORDER BY h.hareket_id;
-- Sonuç: (TRANSFER_CIKIS, LOC-SOG-S010101, 200.000); (TRANSFER_GIRIS, LOC-MRK-A010201, 195.000)

-- Kontrol 7 (Yo-15): Onaylanan sayımların farkı harekete dönüştü: açılışta 800 fazla, spot sayımda 5 eksik
-- SELECT s.sayim_no, t.kod, h.miktar FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id JOIN Stok_Sayim_Detaylari d ON d.sayim_detay_id = h.sayim_detay_id JOIN Stok_Sayimlari s ON s.sayim_id = d.sayim_id WHERE s.sayim_no IN ('SAY-2027-0002', 'SAY-2027-0003') ORDER BY s.sayim_no;
-- Sonuç: (SAY-2027-0002, SAYIM_EKSIK, 5.000); (SAY-2027-0003, SAYIM_FAZLA, 800.000)

-- Kontrol 8 (Yo-15): Uygulama rolü deftere doğrudan yazamaz ama transferi yola çıkarınca hareketi tetikleyici yazar
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0001';
-- SELECT t.kod, l.barkod, h.miktar FROM Stok_Hareketleri h JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = h.lokasyon_id JOIN Transfer_Detaylari d ON d.transfer_detay_id = h.transfer_detay_id WHERE d.transfer_id = (SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001');
-- ROLLBACK;
-- Sonuç: (TRANSFER_CIKIS, LOC-MRK-A010101, 100.000)

-- Kontrol 9 (Yo-15): Farkı sıfır olan sayım satırı hareket üretmez
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES ('SAY-DENEME', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'SPOT', 1, '2027-02-01 08:00:00+03', 'ACIK');
-- INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, sistem_miktari, sayilan_miktar) VALUES ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-DENEME'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), 40, 40);
-- UPDATE Stok_Sayimlari SET durum = 'ONAYLANDI' WHERE sayim_no = 'SAY-DENEME';
-- SELECT count(*) FROM Stok_Hareketleri h JOIN Stok_Sayim_Detaylari d ON d.sayim_detay_id = h.sayim_detay_id JOIN Stok_Sayimlari s ON s.sayim_id = d.sayim_id WHERE s.sayim_no = 'SAY-DENEME';
-- ROLLBACK;
-- Sonuç: 0

-- Deneme 20 (Yo-15): Kaynak lokasyonu soğuk depoda olan kalemi merkez depodan çıkan transfere ekleme
-- INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, kaynak_lokasyon_id, hedef_lokasyon_id, gonderilen_miktar) VALUES ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), 10);
-- Hata Mesajı: ERROR:  Kaynak lokasyon (lokasyon_id=5) transferin (TRF-2027-0001) kaynak deposunda değil
-- Tetiklenen Kısıt: trg_transfer_kontrol (tetikleyici: kaynak lokasyon transferin kaynak deposunda olmalı)

-- Deneme 21 (Yo-15): Hedef lokasyonu yine merkez depoda olan kalem ekleme
-- INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, kaynak_lokasyon_id, hedef_lokasyon_id, gonderilen_miktar) VALUES ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), 10);
-- Hata Mesajı: ERROR:  Hedef lokasyon (lokasyon_id=2) transferin (TRF-2027-0001) hedef deposunda değil
-- Tetiklenen Kısıt: trg_transfer_kontrol (tetikleyici: hedef lokasyon transferin hedef deposunda olmalı)

-- Deneme 22 (Yo-15): Anadolu'nun deposundan Marmara'nın deposuna transfer (firmalar arası sevk irsaliyeyle yapılır)
-- BEGIN;
-- INSERT INTO Depolar (sube_id, kod, ad, depo_tipi) VALUES ((SELECT s.sube_id FROM Isletme_Subeleri s JOIN Isletmeler i ON i.isletme_id = s.isletme_id WHERE i.vergi_no = '9876543210' LIMIT 1), 'DEP-MARMARA', 'Marmara Deposu', 'ANA');
-- INSERT INTO Depo_Transferleri (transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, durum) VALUES ('TRF-DENEME', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MARMARA'), 1, 'TALEP');
-- INSERT INTO Transfer_Detaylari (transfer_id, varyant_id, kaynak_lokasyon_id, gonderilen_miktar) VALUES ((SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-DENEME'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 10);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Transfer (TRF-DENEME) farklı işletmelerin depoları arasında yapılamaz
-- Tetiklenen Kısıt: trg_transfer_kontrol (tetikleyici: iki depo aynı işletmenin olmalı)

-- Deneme 23 (Yo-15): Tamamlanmış transferin gönderilen miktarını sonradan değiştirme
-- UPDATE Transfer_Detaylari SET gonderilen_miktar = 300 WHERE transfer_id = (SELECT transfer_id FROM Depo_Transferleri WHERE transfer_no = 'TRF-2027-0002');
-- Hata Mesajı: ERROR:  Transfer (TRF-2027-0002) TAMAM durumunda, kalemi eklenemez ya da değiştirilemez
-- Tetiklenen Kısıt: trg_transfer_kontrol (tetikleyici: hareketi yazılmış transferin kalemi değişmez)

-- Deneme 24 (Yo-15): Transferi yola çıkmadan doğrudan tamamlama
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Depo_Transferleri SET durum = 'TAMAM' WHERE transfer_no = 'TRF-2027-0001';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Transfer (TRF-2027-0001) TALEP durumundan TAMAM durumuna geçemez
-- Tetiklenen Kısıt: trg_transfer_hareket (tetikleyici: TAMAM'a yalnızca YOLDA'dan geçilir)

-- Deneme 25 (Yo-15): Teslim alınan miktar girilmeden transferi tamamlama
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0001';
-- UPDATE Depo_Transferleri SET durum = 'TAMAM' WHERE transfer_no = 'TRF-2027-0001';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Transfer (TRF-2027-0001) tamamlanamaz: teslim alınan miktarı ya da hedef lokasyonu girilmemiş kalem var
-- Tetiklenen Kısıt: trg_transfer_hareket (tetikleyici: her kalemin teslim alınan miktarı girilmiş olmalı)

-- Deneme 26 (Yo-15): Yoldaki transferi iptal etme
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0001';
-- UPDATE Depo_Transferleri SET durum = 'IPTAL' WHERE transfer_no = 'TRF-2027-0001';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Transfer (TRF-2027-0001) YOLDA durumundan IPTAL durumuna geçemez
-- Tetiklenen Kısıt: trg_transfer_hareket (tetikleyici: çıkışı yazılmış transfer iptal edilemez, teslim alınarak kapatılır)

-- Deneme 27 (Yo-15): app.kullanici_id ayarlanmadan transferi yola çıkarma
-- UPDATE Depo_Transferleri SET durum = 'YOLDA' WHERE transfer_no = 'TRF-2027-0001';
-- Hata Mesajı: ERROR:  Transfer hareketi yazılamadı: app.kullanici_id ayarlanmamış
-- Tetiklenen Kısıt: trg_transfer_hareket (tetikleyici: hareketi yazan kullanıcı bilinmeli)

-- Deneme 28 (Yo-15): Onaylanmış sayımı yeniden açma
-- UPDATE Stok_Sayimlari SET durum = 'ACIK' WHERE sayim_no = 'SAY-2027-0002';
-- Hata Mesajı: ERROR:  Sayım (SAY-2027-0002) ONAYLANDI durumunda, durumu değiştirilemez; düzeltme yeni sayımla yapılır
-- Tetiklenen Kısıt: trg_sayim_onay (tetikleyici: onaylanan sayımın durumu değişmez)

-- Deneme 29 (Yo-15): Merkez depo sayımına soğuk deponun rafını yazıp onaylama
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- INSERT INTO Stok_Sayimlari (sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) VALUES ('SAY-DENEME', (SELECT depo_id FROM Depolar WHERE kod = 'DEP-MRK-01'), 'SPOT', 1, '2027-02-01 08:00:00+03', 'ACIK');
-- INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, sistem_miktari, sayilan_miktar) VALUES ((SELECT sayim_id FROM Stok_Sayimlari WHERE sayim_no = 'SAY-DENEME'), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-GENEL'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 0, 10);
-- UPDATE Stok_Sayimlari SET durum = 'ONAYLANDI' WHERE sayim_no = 'SAY-DENEME';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Sayım (SAY-DENEME) onaylanamaz: sayılan depoda olmayan lokasyon satırı var
-- Tetiklenen Kısıt: trg_sayim_onay (tetikleyici: sayım satırlarının lokasyonu sayılan depoda olmalı)

-- --- Tur 5 Test Senaryoları (Bu-10) ---

-- Deneme 30 (Bu-10): Stok_Hareketleri kaydını güncelleme denemesi (trg_defter_degistirilemez)
-- UPDATE Stok_Hareketleri SET miktar = 1 WHERE hareket_id = (SELECT MIN(hareket_id) FROM Stok_Hareketleri);
-- Hata Mesajı: ERROR:  stok_hareketleri tablosunda UPDATE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.
-- Tetiklenen Kısıt: trg_defter_degistirilemez (tetikleyici: defter satırı değiştirilemez)

-- Deneme 31 (Bu-10): Stok_Hareketleri kaydını silme denemesi (trg_defter_degistirilemez)
-- DELETE FROM Stok_Hareketleri WHERE hareket_id = (SELECT MIN(hareket_id) FROM Stok_Hareketleri);
-- Hata Mesajı: ERROR:  stok_hareketleri tablosunda DELETE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.
-- Tetiklenen Kısıt: trg_defter_degistirilemez (tetikleyici: defter satırı değiştirilemez)

-- Görünümler (Yo-16)

-- Kontrol 10 (Yo-16): vw_transfer_fire: tamamlanan transferde 200 - 195 = 5 adet fire (%2,50), teslim alınmamış transferde boş
-- SELECT transfer_no, durum, gonderilen_miktar, teslim_alinan_miktar, fire_miktari, fire_yuzdesi FROM vw_transfer_fire ORDER BY transfer_no;
-- Sonuç: (TRF-2027-0001, TALEP, 100.000, NULL, NULL, NULL); (TRF-2027-0002, TAMAM, 200.000, 195.000, 5.000, 2.50)

-- Kontrol 11 (Yo-16): vw_ortalama_maliyet: tek girişli ürünlerde ortalama, girişin maliyetidir (maliyetsiz transfer girişi ortalamaya katılmaz)
-- SELECT isletme_id, sku, giris_miktari, ortalama_maliyet FROM vw_ortalama_maliyet ORDER BY sku;
-- Sonuç: (1, ELD-NTR-001-M, 800.000, 9.8000); (1, ELD-NTR-001-S, 1700.000, 9.8000); (1, TRM-DIJ-01-STD, 40.000, 120.0000)

-- Kontrol 12 (Yo-16): 1700 adet 9,80'den, 300 adet 12,80'den girince ortalama (1700 x 9,80 + 300 x 12,80) / 2000 = 10,25 (basit ortalama 11,30 olurdu)
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_stok_hareketi_yaz(2, 1, 1, 'GIRIS', 300, 12.80, NULL);
-- SELECT giris_miktari, ortalama_maliyet FROM vw_ortalama_maliyet WHERE sku = 'ELD-NTR-001-S';
-- ROLLBACK;
-- Sonuç: (2000.000, 10.2500)
