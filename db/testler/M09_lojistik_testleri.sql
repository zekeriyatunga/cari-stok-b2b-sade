-- Modül M9 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M04, M06, M08 verileri ve M09_lojistik_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Yo-11): Teslim tarihi çıkış tarihinden önce olan sevkiyat ekleme
-- INSERT INTO Sevkiyatlar (tasiyici_isletme_id, cikis_tarihi, teslim_tarihi, durum) VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '4567890123'), '2027-02-10 09:00:00+03', '2027-02-09 18:00:00+03', 'TESLIM');
-- Hata Mesajı: ERROR: new row for relation "sevkiyatlar" violates check constraint "chk_sevkiyatlar_tarih"
-- Detay: Failing row contains (3, 3, null, null, null, 2027-02-10 09:00:00+03, 2027-02-09 18:00:00+03, null, 0.00, TESLIM).
-- Tetiklenen Kısıt: chk_sevkiyatlar_tarih (CHECK teslim_tarihi IS NULL OR teslim_tarihi >= cikis_tarihi kısıtı)

-- Deneme 2 (Yo-11): Gönderen ile alıcının aynı işletme olduğu irsaliye ekleme
-- INSERT INTO Irsaliyeler (irsaliye_no, irsaliye_tipi, gonderen_isletme_id, alici_isletme_id, teslimat_adres_id, sevk_tarihi, durum) VALUES ('IRS-HATA-1', 'SEVK', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Genel Merkez'), '2027-02-05 09:00:00+03', 'TASLAK');
-- Hata Mesajı: ERROR: new row for relation "irsaliyeler" violates check constraint "chk_irsaliyeler_gonderen_alici"
-- Detay: Failing row contains (3, IRS-HATA-1, null, SEVK, 1, 1, 1, null, 2027-02-05 09:00:00+03, TASLAK).
-- Tetiklenen Kısıt: chk_irsaliyeler_gonderen_alici (CHECK gonderen_isletme_id <> alici_isletme_id kısıtı)

-- Deneme 3 (Yo-11): Alıcısı Marmara Sağlık olan irsaliyeyi Anadolu Tedarik'in adresine kesme (bileşik FK)
-- INSERT INTO Irsaliyeler (irsaliye_no, irsaliye_tipi, gonderen_isletme_id, alici_isletme_id, teslimat_adres_id, sevk_tarihi, durum) VALUES ('IRS-HATA-2', 'SEVK', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Genel Merkez'), '2027-02-05 09:00:00+03', 'TASLAK');
-- Hata Mesajı: ERROR: insert or update on table "irsaliyeler" violates foreign key constraint "fk_irsaliyeler_teslimat_adres"
-- Detay: Key (teslimat_adres_id, alici_isletme_id)=(1, 2) is not present in table "adresler".
-- Tetiklenen Kısıt: fk_irsaliyeler_teslimat_adres (bileşik FOREIGN KEY (teslimat_adres_id, alici_isletme_id) → Adresler(adres_id, isletme_id))

-- Kontrol 1 (Yo-11): Çıkış tarihi boş, teslim tarihi dolu sevkiyat kabul ediliyor: NULL ile karşılaştırma NULL döner, CHECK yalnız FALSE olunca hata verir
-- INSERT INTO Sevkiyatlar (tasiyici_isletme_id, teslim_tarihi, durum) VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '4567890123'), '2027-03-01 10:00:00+03', 'TESLIM') RETURNING sevkiyat_id, cikis_tarihi, teslim_tarihi;
-- Sonuç: (3, NULL, 2027-03-01 10:00:00+03:00)

-- Deneme 4 (Yo-13): Kaynak ve hedef lokasyonu ikisi de boş irsaliye kalemi ekleme (lot istemeyen termometre: trg_sevk_uygunluk geçer, kısıt yakalar)
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, birim_id, miktar) VALUES ((SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 10);
-- Hata Mesajı: ERROR:  new row for relation "irsaliye_detaylari" violates check constraint "chk_irsaliye_detaylari_lokasyon"
-- Detay: DETAIL:  Failing row contains (11, 1, null, 4, null, 1, 10.000, null, null, null).
-- Tetiklenen Kısıt: chk_irsaliye_detaylari_lokasyon (CHECK num_nonnulls(kaynak_lokasyon_id, hedef_lokasyon_id) >= 1 kısıtı)

-- Deneme 5 (Yo-13): Teslim alınan miktarı sevk edilen miktardan büyük kalem ekleme (termometre)
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, birim_id, miktar, kaynak_lokasyon_id, teslim_alinan_miktar) VALUES ((SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 10, (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 12);
-- Hata Mesajı: ERROR:  new row for relation "irsaliye_detaylari" violates check constraint "chk_irsaliye_detaylari_teslim"
-- Detay: DETAIL:  Failing row contains (12, 1, null, 4, null, 1, 10.000, 1, null, 12.000).
-- Tetiklenen Kısıt: chk_irsaliye_detaylari_teslim (CHECK teslim_alinan_miktar >= 0 AND teslim_alinan_miktar <= miktar kısıtı)

-- Deneme 6 (Yo-13): Eldiven M kalemine başka ürünün lotunu (LOT-2026-001, eldiven S, ONAYLI) bağlama
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id) VALUES ((SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 10, (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'));
-- Hata Mesajı: ERROR:  insert or update on table "irsaliye_detaylari" violates foreign key constraint "fk_irsaliye_detaylari_lot_varyant"
-- Detay: DETAIL:  Key (lot_id, varyant_id)=(1, 2) is not present in table "parti_lotlar".
-- Tetiklenen Kısıt: fk_irsaliye_detaylari_lot_varyant (bileşik FOREIGN KEY (lot_id, varyant_id) → Parti_Lotlar(lot_id, varyant_id))

-- Deneme 7 (Yo-13): Eldiven S için açılmış (henüz sevk edilmemiş) sipariş kalemini termometre varyantıyla sevk etme
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, siparis_detay_id, varyant_id, birim_id, miktar, kaynak_lokasyon_id) VALUES ((SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'), (SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0002' ORDER BY sd.siparis_detay_id LIMIT 1), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 10, (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010201'));
-- Hata Mesajı: ERROR:  insert or update on table "irsaliye_detaylari" violates foreign key constraint "fk_irsaliye_detaylari_siparis_varyant"
-- Detay: DETAIL:  Key (siparis_detay_id, varyant_id)=(3, 4) is not present in table "siparis_detaylari".
-- Tetiklenen Kısıt: fk_irsaliye_detaylari_siparis_varyant (bileşik FOREIGN KEY (siparis_detay_id, varyant_id) → Siparis_Detaylari(siparis_detay_id, varyant_id))

-- Kontrol 2 (Yo-13): İade irsaliyesinin kalemi siparişsiz ve kaynak lokasyonsuz, yalnız hedef lokasyon dolu; platform dışı gönderen için böyle kalır
-- SELECT d.siparis_detay_id, d.kaynak_lokasyon_id, l.barkod AS hedef, d.miktar FROM Irsaliye_Detaylari d JOIN Irsaliyeler i ON i.irsaliye_id = d.irsaliye_id JOIN Depo_Lokasyonlari l ON l.lokasyon_id = d.hedef_lokasyon_id WHERE i.irsaliye_no = 'IRS-2027-000002';
-- Sonuç: (NULL, NULL, LOC-MRK-GENEL, 20.000)

-- --- Tur 5 Test Senaryoları (Bu-11 ve Bu-12) ---

-- Deneme 8 (Bu-12): KARANTINA durumundaki lotu sevk etme (trg_sevk_uygunluk)
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
-- VALUES (
--     (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
--     (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'),
--     (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-002'),
--     (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
--     10,
--     (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-SOG-S010101')
-- );
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=LOT-2026-002, durum=KARANTINA).
-- Tetiklenen Kısıt: trg_sevk_uygunluk (tetikleyici)

-- Deneme 9 (Bu-12): RED durumundaki lotu sevk etme (trg_sevk_uygunluk)
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
-- VALUES (
--     (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
--     (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'),
--     (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-003'),
--     (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
--     5,
--     (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL')
-- );
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=LOT-2026-003, durum=RED).
-- Tetiklenen Kısıt: trg_sevk_uygunluk (tetikleyici)

-- Deneme 10 (Bu-12): Sipariş miktarını aşan sevk (trg_sevk_uygunluk)
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- INSERT INTO Irsaliye_Detaylari (irsaliye_id, siparis_detay_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id)
-- VALUES (
--     (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000001'),
--     (SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0001' AND NOT sd.mal_fazlasi_mi ORDER BY sd.siparis_detay_id LIMIT 1),
--     (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'),
--     (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'),
--     (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
--     1,
--     (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101')
-- );
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Toplam sevk miktarı sipariş miktarını aşamaz (siparis_detay_id=1, siparis=500.000, mevcut_sevk=500.000, eklenen=1.000).
-- Tetiklenen Kısıt: trg_sevk_uygunluk (tetikleyici)

-- Kontrol 3 (Bu-11): İade irsaliyesinde mal kabul (teslim_alinan_miktar boştan doluya) IADE_GIRIS hareketi üretir
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Irsaliye_Detaylari SET teslim_alinan_miktar = 20
--  WHERE irsaliye_id = (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000002');
-- SELECT ht.kod, sh.miktar FROM Stok_Hareketleri sh JOIN Hareket_Tipleri ht ON ht.hareket_tipi_id = sh.hareket_tipi_id
--  WHERE sh.irsaliye_detay_id IN (SELECT irsaliye_detay_id FROM Irsaliye_Detaylari WHERE irsaliye_id = (SELECT irsaliye_id FROM Irsaliyeler WHERE irsaliye_no = 'IRS-2027-000002'));
-- ROLLBACK;
-- Sonuç: (IADE_GIRIS, 20.000)
