-- Modül M5 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M04 verileri ve M05_fiyat_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Yo-08): Satıcı ile alıcının aynı işletme olduğu özel fiyat ekleme
-- INSERT INTO Musteri_Ozel_Fiyatlar (satici_isletme_id, alici_isletme_id, varyant_id, birim_id, para_birimi_id, ozel_fiyat, baslangic, bitis) VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 12.00, '2027-01-01', NULL);
-- Hata Mesajı: ERROR: new row for relation "musteri_ozel_fiyatlar" violates check constraint "chk_musteri_ozel_fiyatlar_satici_alici"
-- Detay: Failing row contains (2, 1, 1, 2, 1, 1, 12.00, 2027-01-01, null).
-- Tetiklenen Kısıt: chk_musteri_ozel_fiyatlar_satici_alici (CHECK satici_isletme_id <> alici_isletme_id kısıtı)

-- Deneme 2 (Yo-08): Aynı alıcı, ürün ve birim için tarihleri çakışan ikinci özel fiyat ekleme
-- INSERT INTO Musteri_Ozel_Fiyatlar (satici_isletme_id, alici_isletme_id, varyant_id, birim_id, para_birimi_id, ozel_fiyat, baslangic, bitis) VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 12.75, '2027-03-01', '2027-09-30');
-- Hata Mesajı: ERROR: conflicting key value violates exclusion constraint "ex_musteri_ozel_fiyatlar_cakisma"
-- Detay: Key (satici_isletme_id, alici_isletme_id, varyant_id, birim_id, daterange(baslangic, bitis, '[]'::text))=(1, 2, 1, 1, [2027-03-01,2027-10-01)) conflicts with existing key (satici_isletme_id, alici_isletme_id, varyant_id, birim_id, daterange(baslangic, bitis, '[]'::text))=(1, 2, 1, 1, [2027-01-01,2027-07-01)).
-- Tetiklenen Kısıt: ex_musteri_ozel_fiyatlar_cakisma (EXCLUDE USING gist: aynı satıcı, alıcı, varyant, birim ve çakışan daterange)

-- Fiyat fonksiyonu denemeleri: önce o tarihte geçerli müşteriye özel fiyat, yoksa varyantın liste fiyatı
-- Ön koşul: db/04_fonksiyon_trigger/fn_efektif_birim_fiyat.sql ve fn_birim_cevir.sql yüklenmiş olmalıdır.

-- Kontrol 1 (Sade-55): Anadolu -> Marmara, eldiven S, 100 adet, 2027-03-01: özel fiyat dönemi içinde (beklenen 13.00)
-- SELECT fn_efektif_birim_fiyat((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 100, '2027-03-01');
-- Sonuç: 13.00

-- Kontrol 2 (Sade-55): Aynı alıcı, 2027-08-01: özel fiyat bitmiş, varyantın liste fiyatı (beklenen 14.50)
-- SELECT fn_efektif_birim_fiyat((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 100, '2027-08-01');
-- Sonuç: 14.50

-- Kontrol 3 (Sade-55): Anadolu -> Ege Lojistik: özel fiyatı yok, varyantın liste fiyatı (beklenen 14.50)
-- SELECT fn_efektif_birim_fiyat((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '4567890123'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 300, '2027-03-01');
-- Sonuç: 14.50

-- Kontrol 4 (Sade-55): Anadolu -> Ege, eldiven M, 1 KOLI: liste fiyatı x 1000 adet (beklenen 14500.00)
-- SELECT fn_efektif_birim_fiyat((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '4567890123'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT birim_id FROM Birimler WHERE kod = 'KOLI'), 1, '2027-03-01');
-- Sonuç: 14500.00

-- Kontrol 5 (Sade-55): Anadolu -> Marmara, eldiven S, 1 KOLI: özel fiyat adet başına tanımlı, temel birimde bulunup çarpanla çevriliyor 13,00 x 1000 (beklenen 13000.00)
-- SELECT fn_efektif_birim_fiyat((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'KOLI'), 1, '2027-03-01');
-- Sonuç: 13000.00
