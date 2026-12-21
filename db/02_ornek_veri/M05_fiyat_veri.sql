-- Modül M5 Örnek Verileri: Müşteriye Özel Fiyat
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01_referans_veri.sql, M02_isletme_veri.sql ve M04_katalog_veri.sql yüklenmiş olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez, otomatik artar. Satıcı Anadolu Tedarik, alıcı Marmara Sağlık.

-- 1. Musteri_Ozel_Fiyatlar (36) — Marmara Sağlık'a eldiven S beden için ilk 6 ay özel fiyat
INSERT INTO Musteri_Ozel_Fiyatlar (satici_isletme_id, alici_isletme_id, varyant_id, birim_id, para_birimi_id, ozel_fiyat, baslangic, bitis) VALUES
    ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 13.00, '2027-01-01', '2027-06-30');
