-- Modül M4 Örnek Verileri: Ürün Kataloğu
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M03_rbac_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. INSERT sırası FK bağımlılık sırasındadır.

-- 1. Birimler (22) — 5 birim (kesirli olanlar kg ve litre)
INSERT INTO Birimler (kod, ad, unece_kodu, kesirli_mi) VALUES
    ('ADET', 'Adet', 'C62', FALSE),
    ('KOLI', 'Koli', 'BX', FALSE),
    ('PALET', 'Palet', 'PF', FALSE),
    ('KG', 'Kilogram', 'KGM', TRUE),
    ('LT', 'Litre', 'LTR', TRUE);

-- 2. Vergi_Tanimlari (23) — 3 KDV tanımı, 1 tevkifat
INSERT INTO Vergi_Tanimlari (vergi_tipi, kod, ad) VALUES
    ('KDV', 'KDV1', 'KDV %1'),
    ('KDV', 'KDV10', 'KDV %10'),
    ('KDV', 'KDV20', 'KDV %20'),
    ('TEVKIFAT', 'TEV_7_10', 'KDV Tevkifatı 7/10');

-- 3. Kategoriler (20) — 2 kök kategori, sonra 3 alt kategori (alt kategoriler kökleri alt sorguyla bulur)
INSERT INTO Kategoriler (ust_kategori_id, kod, ad, lot_zorunlu_mu, skt_zorunlu_mu) VALUES
    (NULL, 'MEDIKAL', 'Medikal Ürünler', FALSE, FALSE),
    (NULL, 'GIDA', 'Gıda Ürünleri', FALSE, FALSE);

INSERT INTO Kategoriler (ust_kategori_id, kod, ad, lot_zorunlu_mu, skt_zorunlu_mu) VALUES
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MEDIKAL'), 'MED-SARF', 'Tek Kullanımlık Sarf Malzemeleri', TRUE, TRUE),
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MEDIKAL'), 'MED-CIHAZ', 'Medikal Cihazlar', FALSE, FALSE),
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'GIDA'), 'GIDA-ICECEK', 'İçecekler', TRUE, TRUE);

-- 4. Markalar (21) — 3 marka
INSERT INTO Markalar (kod, ad, mensei_ulke_id) VALUES
    ('BEYBI', 'Beybi', (SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR')),
    ('HARTMANN', 'Hartmann', (SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'DE')),
    ('3M', '3M', (SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'US'));

-- 5. Urunler (25) — 3 ürün, hepsini Anadolu Tedarik tanımlıyor (termometrede marka boş bırakıldı)
INSERT INTO Urunler (tanimlayan_isletme_id, kategori_id, marka_id, temel_birim_id, kdv_vergi_id, urun_kodu, ad, gtip_kodu, urun_tipi) VALUES
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'),
    (SELECT marka_id FROM Markalar WHERE kod = 'BEYBI'),
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    (SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'),
    'ELD-NTR-001', 'Nitril Muayene Eldiveni (Pudrasız)', '401512', 'TICARI'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'),
    (SELECT marka_id FROM Markalar WHERE kod = '3M'),
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    (SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'),
    'MSK-CER-3K', 'Cerrahi Maske 3 Katlı Lastikli', '630790', 'TICARI'
),
(
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-CIHAZ'),
    NULL,
    (SELECT birim_id FROM Birimler WHERE kod = 'ADET'),
    (SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'),
    'TRM-DIJ-01', 'Dijital Ateş Ölçer', '902519', 'TICARI'
);

-- 6. Urun_Birim_Donusumleri (26) — 2 koli dönüşümü (1 koli eldiven = 1000 adet, 1 koli maske = 2000 adet)
INSERT INTO Urun_Birim_Donusumleri (urun_id, birim_id, carpan, barkod, agirlik_kg, hacim_desi) VALUES
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT birim_id FROM Birimler WHERE kod = 'KOLI'), 1000, '8691234500011', 6.500, 60.000),
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'MSK-CER-3K'), (SELECT birim_id FROM Birimler WHERE kod = 'KOLI'), 2000, '8691234500028', 4.200, 48.000);

-- 7. Urun_Varyantlari (28) — eldivende 2 beden, diğerlerinde 1 varyant (fiyatlar TRY, temel birim başına)
INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, gtin, varyant_adi, liste_fiyati) VALUES
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'ELD-NTR-001-S', '08691234500110', 'S Beden', 14.50),
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'ELD-NTR-001-M', '08691234500127', 'M Beden', 14.50),
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'MSK-CER-3K'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'MSK-CER-3K-MAVI', NULL, 'Mavi', 3.25),
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'TRM-DIJ-01'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'TRM-DIJ-01-STD', '08691234500134', 'Standart', 185.00);

-- 8. Vergi_Oran_Donemleri (24) — KDV %20 ve %10 için art arda iki dönem (ikincisi süresiz), diğerleri tek dönem
INSERT INTO Vergi_Oran_Donemleri (vergi_id, oran_yuzde, baslangic, bitis) VALUES
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'), 18.00, '2018-01-01', '2023-07-09'),
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'), 20.00, '2023-07-10', NULL),
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'), 8.00, '2018-01-01', '2023-07-09'),
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'), 10.00, '2023-07-10', NULL),
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV1'), 1.00, '2018-01-01', NULL),
    ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'TEV_7_10'), 70.00, '2018-01-01', NULL);

-- 9. Ozellik_Tanimlari (29) — 3 özellik (metin, mantıksal, sayı)
INSERT INTO Ozellik_Tanimlari (kategori_id, kod, ad, veri_tipi, birim_etiketi, zorunlu_mu) VALUES
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), 'BEDEN', 'Beden', 'METIN', NULL, TRUE),
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), 'STERIL_MI', 'Steril mi', 'MANTIKSAL', NULL, FALSE),
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-CIHAZ'), 'OLCUM_UST_SINIR', 'Ölçüm üst sınırı', 'SAYI', '°C', FALSE);

-- 10. Varyant_Ozellik_Degerleri (30) — 4 değer, her satırda yalnızca bir değer sütunu dolu
INSERT INTO Varyant_Ozellik_Degerleri (varyant_id, ozellik_id, deger_metin, deger_sayi, deger_tarih, deger_mantiksal) VALUES
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN'), 'S', NULL, NULL, NULL),
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN'), 'M', NULL, NULL, NULL),
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'STERIL_MI'), NULL, NULL, NULL, FALSE),
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'OLCUM_UST_SINIR'), NULL, 42.9, NULL, NULL);

-- 11. Urun_Fiyat_Gecmisi (32) — 2 fiyat değişikliği (ileride tetikleyici yazacak, şimdilik elle)
INSERT INTO Urun_Fiyat_Gecmisi (varyant_id, eski_fiyat, yeni_fiyat, degistiren_id, degisim_tarihi) VALUES
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), 12.90, 14.50, (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), '2026-11-01 09:30:00+03'),
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), 2.95, 3.25, NULL, '2026-12-01 10:00:00+03');
