-- Modül M2 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Zekeriya
-- Not: Her satır tek tek çalıştırıldığında altında belirtilen kısıt hatasını vermelidir.

-- Deneme 1: vergi_no 10-11 hane rakam değilse (harf içeriyor veya kısa) -> chk_isletmeler_vergi_no CHECK hatası
-- INSERT INTO Isletmeler (vergi_no, vergi_dairesi_id, isletme_tipi, unvan) VALUES ('12345ABC', 1, 'ALICI', 'Hatalı Vergi No A.Ş.');
-- Beklenen Hata: ERROR: new row for relation "isletmeler" violates check constraint "chk_isletmeler_vergi_no"

-- Deneme 2: Geçersiz adres_tipi -> chk_adresler_tip CHECK hatası
-- INSERT INTO Adresler (isletme_id, ilce_id, adres_tipi, acik_adres) VALUES (1, 1, 'EV_ADRESI', 'Test Sokak No:1');
-- Beklenen Hata: ERROR: new row for relation "adresler" violates check constraint "chk_adresler_tip"

-- Deneme 3: Başka bir işletmeye ait adresi şubeye bağlama -> fk_isletme_subeleri_adres_isletme BİLEŞİK FK hatası
-- INSERT INTO Isletme_Subeleri (isletme_id, adres_id, sube_kodu, ad, merkez_mi)
-- VALUES (
--     (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
--     (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Genel Merkez'),
--     'SUB-HATA', 'Yanlış Firma Adresli Şube', FALSE
-- );
-- Beklenen Hata: ERROR: insert or update on table "isletme_subeleri" violates foreign key constraint "fk_isletme_subeleri_adres_isletme"

-- Deneme 4: Aynı işletmeye ikinci bir merkez şube (merkez_mi = TRUE) ekleme -> uq_isletme_subeleri_tek_merkez KISMİ UNIQUE INDEX hatası
-- INSERT INTO Isletme_Subeleri (isletme_id, adres_id, sube_kodu, ad, merkez_mi)
-- VALUES (
--     (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
--     (SELECT adres_id FROM Adresler WHERE baslik = 'Anadolu Tedarik Kuzey Lojistik Sahası'),
--     'MRK-02', 'İkinci Merkez Şube Denemesi', TRUE
-- );
-- Beklenen Hata: ERROR: duplicate key value violates unique constraint "uq_isletme_subeleri_tek_merkez"

-- Deneme 5 (Sade-55): Listede olmayan isletme_tipi (BAYI) ile işletme ekleme -> chk_isletmeler_tip CHECK hatası
-- INSERT INTO Isletmeler (vergi_no, vergi_dairesi_id, isletme_tipi, unvan) VALUES ('1112223334', 1, 'BAYI', 'Geçersiz Tipli Firma A.Ş.');
-- Hata Mesajı: ERROR:  new row for relation "isletmeler" violates check constraint "chk_isletmeler_tip"
-- Detay: DETAIL:  Failing row contains (6, 1112223334, 1, BAYI, null, Geçersiz Tipli Firma A.Ş., null, f, f, t).
-- Tetiklenen Kısıt: chk_isletmeler_tip (CHECK isletme_tipi IN ('ALICI', 'SATICI', 'HER_IKISI', 'LOJISTIK'))
