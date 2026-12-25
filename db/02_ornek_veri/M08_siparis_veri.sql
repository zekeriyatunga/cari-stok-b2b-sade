-- Modül M8 Örnek Verileri: Sipariş
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql, M01..M03 verileri, M06_depo_veri.sql, M07_teklif_veri.sql yüklenmiş ve
--           Yoldaş'ın ürün tabloları (Birimler, Urun_Varyantlari) ile Depo_Lokasyonlari (Buğra) dolu olmalıdır.
-- Not: Kimlik (PK) sütunlarına değer verilmez. Alıcı = Marmara Sağlık, satıcı = Anadolu Tedarik. Siparişi alıcının kullanıcısı açar, onayı zekeriya.admin verir.
--      Teslimat/fatura adresi alıcı işletmenin kendi adreslerinden seçilir (bileşik FK bunu zorunlu kılar).
-- Not: genel_toplam KDV dahildir ve kalemlerle uyumludur. trg_belge_toplam kuruluysa kalemler eklenince aynı değeri hesaplar.

-- 1. Siparis_Durumlari (55) — 7 durum
INSERT INTO Siparis_Durumlari (kod, ad, sira_no, stok_rezerve_eder_mi, iptal_edilebilir_mi) VALUES
    ('TASLAK',        'Taslak',           1, FALSE, TRUE),
    ('ONAY_BEKLIYOR', 'Onay Bekliyor',    2, FALSE, TRUE),
    ('ONAYLANDI',     'Onaylandı',        3, TRUE,  TRUE),
    ('HAZIRLANIYOR',  'Hazırlanıyor',     4, TRUE,  TRUE),
    ('KISMI_SEVK',    'Kısmi Sevk',       5, TRUE,  FALSE),
    ('TAMAMLANDI',    'Tamamlandı',       6, FALSE, FALSE),
    ('IPTAL',         'İptal Edildi',     7, FALSE, FALSE);

-- 2. Siparisler (56) — 1. sipariş teklifle ilişkili, 2. sipariş tekliften bağımsız
INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teklif_id,
                        teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, kur_degeri,
                        genel_toplam, olusturan_id) VALUES
(
    'SIP-2027-0001',
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    (SELECT teklif_id FROM Teklifler WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 2),
    (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210') ORDER BY adres_id LIMIT 1),
    (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210') ORDER BY adres_id LIMIT 1),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAYLANDI'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    1, 6840.00,
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'marmara.satinalma')
),
(
    'SIP-2027-0002',
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'),
    (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'),
    NULL,
    (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210') ORDER BY adres_id LIMIT 1),
    (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210') ORDER BY adres_id LIMIT 1),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'),
    (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1),
    1, 13800.00,
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'marmara.satinalma')
);

-- 1. siparişin teklifi artık siparişe dönüştü; aynı teklif ikinci kez siparişe çevrilemesin
UPDATE Teklifler SET durum = 'SIPARIS' WHERE teklif_no = 'TKL-2027-0001' AND revizyon_no = 2;

-- 3. Siparis_Detaylari (57) — 1. siparişe 2 kalem (biri mal fazlası), 2. siparişe 1 kalem
INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani, mal_fazlasi_mi) VALUES
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    500.000, 12.00, 5.00, 20.00, FALSE
),
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    50.000, 0.00, 0, 20.00, TRUE
),
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0002'),
    (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1),
    (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1),
    1000.000, 11.50, 0, 20.00, FALSE
);

-- 4. Siparis_Durum_Tarihcesi (58) — 1. siparişin durum geçmişi (ilk kayıtta eski durum boş)
INSERT INTO Siparis_Durum_Tarihcesi (siparis_id, eski_durum_id, yeni_durum_id, kullanici_id) VALUES
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'),
    NULL,
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'),
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'marmara.satinalma')
),
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAY_BEKLIYOR'),
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'marmara.satinalma')
),
(
    (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAY_BEKLIYOR'),
    (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAYLANDI'),
    (SELECT kullanici_id FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin')
);

-- 5. Stok_Rezervasyonlari (60) — onaylanan siparişin 1. kalemi için LOT-2026-001 rafından aktif rezervasyon
-- Not: trg_rezervasyon_bakiye, bu rafın Stok_Bakiyeleri.rezerve_miktar değerini 500 yapar.
INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar, durum) VALUES
(
    (SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd
       JOIN Siparisler s ON s.siparis_id = sd.siparis_id
      WHERE s.siparis_no = 'SIP-2027-0001' ORDER BY sd.siparis_detay_id LIMIT 1),
    (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'),
    (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'),
    500.000, 'AKTIF'
);
