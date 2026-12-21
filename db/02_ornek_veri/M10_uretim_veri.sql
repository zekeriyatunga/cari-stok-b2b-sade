-- Modül M10 Örnek Verileri: Üretim ve Kalite
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql ve M01-M04 verileri yüklenmiş olmalıdır. Uretim_Emirleri için Depo_Lokasyonlari (Buğra, Bu-04),
--           Kalite_Kontrol_Kayitlari için Parti_Lotlar (Buğra, Bu-05) dolu olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. Reçetenin mamulü olarak burada bir SET ürünü eklenir.

-- 1. Set ürünü ve varyantı (25, 28) — reçetenin ürettiği mamul
INSERT INTO Urunler (tanimlayan_isletme_id, kategori_id, marka_id, temel_birim_id, kdv_vergi_id, urun_kodu, ad, gtip_kodu, urun_tipi) VALUES
    ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), NULL, (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), (SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'), 'SET-PANSUMAN-01', 'Pansuman Seti (2 eldiven + 1 maske)', NULL, 'SET');

INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, gtin, varyant_adi, liste_fiyati) VALUES
    ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'SET-PANSUMAN-01'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'SET-PANSUMAN-01-STD', NULL, 'Standart', 34.90);

-- 2. Receteler (69) — 1 reçete
INSERT INTO Receteler (mamul_varyant_id, kod, versiyon, standart_miktar, aktif_mi) VALUES
    ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'SET-PANSUMAN-01-STD'), 'RCT-PANSUMAN-01', 1, 1, TRUE);

-- 3. Recete_Bilesenleri (70) — 2 bileşen (maskede %2 fire)
INSERT INTO Recete_Bilesenleri (recete_id, bilesen_varyant_id, birim_id, miktar, fire_orani) VALUES
    ((SELECT recete_id FROM Receteler WHERE kod = 'RCT-PANSUMAN-01'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 2, 0),
    ((SELECT recete_id FROM Receteler WHERE kod = 'RCT-PANSUMAN-01'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 1, 2.00);

-- 4. Kalite_Kontrol_Kriterleri (72) — sarf kategorisi için 2 kriter (ambalaj kritik, nem değil)
INSERT INTO Kalite_Kontrol_Kriterleri (kategori_id, kod, ad, min_deger, max_deger, kritik_mi) VALUES
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), 'AMBALAJ', 'Ambalaj bütünlüğü', NULL, NULL, TRUE),
    ((SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), 'NEM', 'Nem oranı (%)', 0, 12, FALSE);

-- 5. Uretim_Emirleri (71) — 1 planlanmış emir (Depo_Lokasyonlari dolu olmalı)
INSERT INTO Uretim_Emirleri (recete_id, uretim_lokasyon_id, emir_no, planlanan_miktar, sorumlu_id, durum, baslangic, bitis) VALUES
    ((SELECT recete_id FROM Receteler WHERE kod = 'RCT-PANSUMAN-01'), (SELECT lokasyon_id FROM Depo_Lokasyonlari ORDER BY lokasyon_id LIMIT 1), 'UE-2027-0001', 500, (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 'PLANLANDI', NULL, NULL);

-- 6. Kalite_Kontrol_Kayitlari (73) — ilk lot için 2 sonuç (Parti_Lotlar dolu olmalı)
INSERT INTO Kalite_Kontrol_Kayitlari (lot_id, kriter_id, uzman_id, olculen_deger, uygun_mu) VALUES
    ((SELECT lot_id FROM Parti_Lotlar ORDER BY lot_id LIMIT 1), (SELECT kriter_id FROM Kalite_Kontrol_Kriterleri WHERE kod = 'AMBALAJ'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), NULL, TRUE),
    ((SELECT lot_id FROM Parti_Lotlar ORDER BY lot_id LIMIT 1), (SELECT kriter_id FROM Kalite_Kontrol_Kriterleri WHERE kod = 'NEM'), (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), 8.5, TRUE);
