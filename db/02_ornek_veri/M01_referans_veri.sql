-- Modül M1 Örnek Verileri: Referans Veriler (01-08)
-- Sahibi: Emin
-- Ön koşul: db/kur.sql çalıştırılmış olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. INSERT sırası FK bağımlılık sırasındadır.

-- 1. Para_Birimleri (01) — TRY, USD, EUR
INSERT INTO Para_Birimleri (kod_iso, ad, sembol) VALUES
    ('TRY', 'Türk Lirası', '₺'),
    ('USD', 'ABD Doları', '$'),
    ('EUR', 'Euro', '€');

-- 2. Doviz_Kurlari (02) — USD ve EUR için 2'şer gün
INSERT INTO Doviz_Kurlari (para_birimi_id, kur_tarihi, alis, satis) VALUES
    ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), '2026-12-01', 34.8000, 34.9200),
    ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), '2026-12-02', 34.8500, 34.9800),
    ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'EUR'), '2026-12-01', 36.7000, 36.8500),
    ((SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'EUR'), '2026-12-02', 36.7800, 36.9400);

-- 3. Ulkeler (03) — TR dahil 3 ülke
INSERT INTO Ulkeler (iso_kodu, ad, varsayilan_pb_id) VALUES
    ('TR', 'Türkiye', (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY')),
    ('DE', 'Almanya', (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'EUR')),
    ('US', 'Amerika Birleşik Devletleri', (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'));

-- 4. Iller (04) — 5 Türkiye ili
INSERT INTO Iller (ulke_id, plaka_kodu, ad) VALUES
    ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '34', 'İstanbul'),
    ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '06', 'Ankara'),
    ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '35', 'İzmir'),
    ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '16', 'Bursa'),
    ((SELECT ulke_id FROM Ulkeler WHERE iso_kodu = 'TR'), '41', 'Kocaeli');

-- 5. Ilceler (05) — Toplam 10 ilçe (her il için 2 ilçe)
INSERT INTO Ilceler (il_id, ad) VALUES
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), 'Kadıköy'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), 'Başakşehir'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '06'), 'Çankaya'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '06'), 'Yenimahalle'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '35'), 'Konak'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '35'), 'Bornova'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '16'), 'Nilüfer'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '16'), 'Osmangazi'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '41'), 'İzmit'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '41'), 'Gebze');

-- 6. Bankalar (06) — 5 banka
INSERT INTO Bankalar (eft_kodu, ad) VALUES
    ('0010', 'T.C. Ziraat Bankası A.Ş.'),
    ('0015', 'Türkiye Vakıflar Bankası T.A.O.'),
    ('0046', 'Akbank T.A.Ş.'),
    ('0062', 'Türkiye Garanti Bankası A.Ş.'),
    ('0064', 'Türkiye İş Bankası A.Ş.');

-- 7. Vergi_Daireleri (07) — 5 vergi dairesi
INSERT INTO Vergi_Daireleri (il_id, daire_kodu, ad) VALUES
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), '034251', 'İkitelli Vergi Dairesi'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '34'), '034260', 'Kadıköy Vergi Dairesi'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '06'), '006253', 'Çankaya Vergi Dairesi'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '35'), '035259', 'Kordon Vergi Dairesi'),
    ((SELECT il_id FROM Iller WHERE plaka_kodu = '16'), '016251', 'Nilüfer Vergi Dairesi');
