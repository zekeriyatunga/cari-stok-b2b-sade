-- Modül M1 Kısıt Doğrulama Denemeleri (Em-05)
-- Sahibi: Emin
-- Ön koşul: db/kur.sql ve db/02_ornek_veri/M01_referans_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1: Aynı kod_iso değerini iki kez ekleme
-- INSERT INTO Para_Birimleri (kod_iso, ad, sembol) VALUES ('TRY', 'Türk Lirası Tekrar', '₺');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "para_birimleri_kod_iso_key"
-- Detay: DETAIL:  Key (kod_iso)=(TRY) already exists.
-- Tetiklenen Kısıt: para_birimleri_kod_iso_key (UNIQUE kısıtı)

-- Deneme 2: 3 karakterden uzun kod_iso ekleme
-- INSERT INTO Para_Birimleri (kod_iso, ad, sembol) VALUES ('TRYX', 'Uzun Kodlu Para Birimi', '₺');
-- Hata Mesajı: ERROR: value too long for type character(3)
-- Tetiklenen Kısıt: CHAR(3) veri tipi uzunluk kısıtı

-- Deneme 3: Döviz kuru alış değerini sıfır (0) girme
-- INSERT INTO Doviz_Kurlari (para_birimi_id, kur_tarihi, alis, satis) VALUES ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), '2026-12-10', 0.0000, 35.0000);
-- Hata Mesajı: ERROR: new row for relation "doviz_kurlari" violates check constraint "chk_doviz_kurlari_alis_pozitif"
-- Detay: DETAIL:  Failing row contains (5, 2, 2026-12-10, 0.0000, 35.0000).
-- Tetiklenen Kısıt: chk_doviz_kurlari_alis_pozitif (CHECK alis > 0 kısıtı)

-- Deneme 4: Döviz kuru satış değerini alış değerinden küçük girme
-- INSERT INTO Doviz_Kurlari (para_birimi_id, kur_tarihi, alis, satis) VALUES ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), '2026-12-10', 35.5000, 35.1000);
-- Hata Mesajı: ERROR: new row for relation "doviz_kurlari" violates check constraint "chk_doviz_kurlari_satis_ge_alis"
-- Detay: DETAIL:  Failing row contains (6, 2, 2026-12-10, 35.5000, 35.1000).
-- Tetiklenen Kısıt: chk_doviz_kurlari_satis_ge_alis (CHECK satis >= alis kısıtı)

-- Deneme 5: Aynı gün ve aynı para birimi için ikinci kur kaydı girme
-- INSERT INTO Doviz_Kurlari (para_birimi_id, kur_tarihi, alis, satis) VALUES ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), '2026-12-01', 34.9000, 35.0500);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_doviz_kurlari_pb_tarih"
-- Detay: DETAIL:  Key (para_birimi_id, kur_tarihi)=(2, 2026-12-01) already exists.
-- Tetiklenen Kısıt: uq_doviz_kurlari_pb_tarih (UNIQUE(para_birimi_id, kur_tarihi) tablo kısıtı)

-- Deneme 6: Var olmayan ulke_id ile il ekleme
-- INSERT INTO Iller (ulke_id, plaka_kodu, ad) VALUES (9999, '99', 'Olmayan Ülke İli');
-- Hata Mesajı: ERROR: insert or update on table "iller" violates foreign key constraint "iller_ulke_id_fkey"
-- Detay: DETAIL:  Key (ulke_id)=(9999) is not present in table "ulkeler".
-- Tetiklenen Kısıt: iller_ulke_id_fkey (FOREIGN KEY kısıtı)

-- Deneme 7: Aynı ilde aynı ilçe adını iki kez ekleme
-- INSERT INTO Ilceler (il_id, ad) VALUES ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), 'Kadıköy');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_ilceler_il_ad"
-- Detay: DETAIL:  Key (il_id, ad)=(1, Kadıköy) already exists.
-- Tetiklenen Kısıt: uq_ilceler_il_ad (UNIQUE(il_id, ad) tablo kısıtı)

-- Deneme 8: Aynı daire_kodu değerini iki kez ekleme
-- INSERT INTO Vergi_Daireleri (il_id, daire_kodu, ad) VALUES ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), '034251', 'Mükerrer Vergi Dairesi');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "vergi_daireleri_daire_kodu_key"
-- Detay: DETAIL:  Key (daire_kodu)=(034251) already exists.
-- Tetiklenen Kısıt: vergi_daireleri_daire_kodu_key (UNIQUE kısıtı)

-- Deneme 9 (Em-02): Aynı iso_kodu ile ikinci ülke ekleme
-- INSERT INTO Ulkeler (iso_kodu, ad) VALUES ('TR', 'Mükerrer Türkiye');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "ulkeler_iso_kodu_key"
-- Detay: DETAIL:  Key (iso_kodu)=(TR) already exists.
-- Tetiklenen Kısıt: ulkeler_iso_kodu_key (UNIQUE kısıtı)

-- Deneme 10 (Em-02): Aynı ülkede aynı il adını ikinci kez ekleme
-- INSERT INTO Iller (ulke_id, plaka_kodu, ad) VALUES ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '99', 'İstanbul');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_iller_ulke_ad"
-- Detay: DETAIL:  Key (ulke_id, ad)=(1, İstanbul) already exists.
-- Tetiklenen Kısıt: uq_iller_ulke_ad (UNIQUE (ulke_id, ad))
