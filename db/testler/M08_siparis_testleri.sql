-- Modül M8 (Sipariş) Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Zekeriya
-- Ön koşul: db/kur.sql, M01-M03 ve M06 verileri, M07_teklif_veri.sql ve M08_siparis_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Zk-M8): Aynı sira_no ile ikinci sipariş durumu ekleme
-- INSERT INTO Siparis_Durumlari (kod, ad, sira_no) VALUES ('YENI_DURUM', 'Yeni Durum', 1);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "siparis_durumlari_sira_no_key"
-- Detay: DETAIL:  Key (sira_no)=(1) already exists.
-- Tetiklenen Kısıt: siparis_durumlari_sira_no_key (UNIQUE sira_no)

-- Deneme 2 (Zk-M8): Alıcı ve satıcı aynı işletme olan sipariş ekleme
-- INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, olusturan_id) VALUES ('SIP-HATA-1', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1));
-- Hata Mesajı: ERROR: new row for relation "siparisler" violates check constraint "chk_siparisler_alici_satici"
-- Detay: DETAIL:  Failing row contains (3, SIP-HATA-1, 1, 1, null, null, null, 1, 1, 1, 1, 1.0000, 2026-12-14 13:52:41.271539+00, 0.00, 1).
-- Tetiklenen Kısıt: chk_siparisler_alici_satici (CHECK alici <> satici)

-- Deneme 3 (Zk-M8): Teslimat adresi alıcıya değil satıcıya ait olan sipariş ekleme (bileşik FK)
-- INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, olusturan_id) VALUES ('SIP-HATA-2', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1));
-- Hata Mesajı: ERROR: insert or update on table "siparisler" violates foreign key constraint "fk_siparisler_teslimat_adres"
-- Detay: DETAIL:  Key (teslimat_adres_id, alici_isletme_id)=(3, 1) is not present in table "adresler".
-- Tetiklenen Kısıt: fk_siparisler_teslimat_adres (bileşik FOREIGN KEY (teslimat_adres_id, alici_isletme_id))

-- Deneme 4 (Zk-M8): Sıfır kur değeriyle sipariş ekleme
-- INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, kur_degeri, olusturan_id) VALUES ('SIP-HATA-3', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 0, (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1));
-- Hata Mesajı: ERROR: new row for relation "siparisler" violates check constraint "chk_siparisler_kur"
-- Detay: DETAIL:  Failing row contains (5, SIP-HATA-3, 1, 2, null, null, null, 1, 1, 1, 1, 0.0000, 2026-12-14 13:52:41.374583+00, 0.00, 1).
-- Tetiklenen Kısıt: chk_siparisler_kur (CHECK kur_degeri > 0)

-- Deneme 5 (Zk-M8): Sipariş detayında sıfır miktar girme
-- INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, kdv_orani) VALUES ((SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1), 0, 10.00, 20);
-- Hata Mesajı: ERROR: new row for relation "siparis_detaylari" violates check constraint "chk_siparis_detaylari_miktar"
-- Detay: DETAIL:  Failing row contains (4, 1, 1, 1, 0.000, 10.00, 0.00, 20.00, f).
-- Tetiklenen Kısıt: chk_siparis_detaylari_miktar (CHECK miktar > 0)

-- Deneme 6 (Zk-M8): Sipariş detayında negatif birim fiyat girme
-- INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, kdv_orani) VALUES ((SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0001'), (SELECT varyant_id FROM Urun_Varyantlari ORDER BY varyant_id LIMIT 1), (SELECT birim_id FROM Birimler ORDER BY birim_id LIMIT 1), 5, -1.00, 20);
-- Hata Mesajı: ERROR: new row for relation "siparis_detaylari" violates check constraint "chk_siparis_detaylari_fiyat"
-- Detay: DETAIL:  Failing row contains (5, 1, 1, 1, 5.000, -1.00, 0.00, 20.00, f).
-- Tetiklenen Kısıt: chk_siparis_detaylari_fiyat (CHECK birim_fiyat >= 0)

-- Deneme 7 (Zk-M8): Geçersiz durum değeriyle stok rezervasyonu ekleme
-- INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, miktar, durum) VALUES ((SELECT siparis_detay_id FROM Siparis_Detaylari ORDER BY siparis_detay_id LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari ORDER BY lokasyon_id LIMIT 1), 10, 'BEKLEMEDE');
-- Hata Mesajı: ERROR: new row for relation "stok_rezervasyonlari" violates check constraint "chk_stok_rezervasyonlari_durum"
-- Detay: DETAIL:  Failing row contains (2, 1, 1, null, 10.000, BEKLEMEDE, 2026-12-14 13:52:41.691713+00).
-- Tetiklenen Kısıt: chk_stok_rezervasyonlari_durum (CHECK durum IN ('AKTIF','SEVK','IPTAL'))

-- Tetikleyici denemeleri (Tur 4)
-- Ön koşul: db/04_fonksiyon_trigger altındaki trg_belge_toplam ve trg_siparis_durum_tarihce dosyaları yüklenmiş olmalıdır.
-- Not: Veriyi değiştiren denemeler BEGIN ... ROLLBACK arasındadır, kalıcı değişiklik yapmaz.

-- Kontrol 1 (Tur4): Kalem silinince sipariş toplamı yeniden hesaplanır (tek kalem silindiği için 0)
-- BEGIN;
-- DELETE FROM Siparis_Detaylari WHERE siparis_id = (SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0002');
-- SELECT genel_toplam FROM Siparisler WHERE siparis_no = 'SIP-2027-0002';
-- ROLLBACK;
-- Sonuç: 0.00

-- Kontrol 2 (Tur4): Durum değişince geçiş, yapan kullanıcıyla birlikte tarihçeye yazılır
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAY_BEKLIYOR') WHERE siparis_no = 'SIP-2027-0002';
-- SELECT e.kod, y.kod, t.kullanici_id FROM Siparis_Durum_Tarihcesi t JOIN Siparis_Durumlari e ON e.durum_id = t.eski_durum_id JOIN Siparis_Durumlari y ON y.durum_id = t.yeni_durum_id JOIN Siparisler s ON s.siparis_id = t.siparis_id WHERE s.siparis_no = 'SIP-2027-0002';
-- ROLLBACK;
-- Sonuç: TASLAK, ONAY_BEKLIYOR, 1

-- Deneme 8 (Tur4): app.kullanici_id ayarlanmadan sipariş durumunu değiştirme
-- UPDATE Siparisler SET durum_id = (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'ONAY_BEKLIYOR') WHERE siparis_no = 'SIP-2027-0002';
-- Hata Mesajı: ERROR: Sipariş durumu değiştirilemedi: app.kullanici_id ayarlanmamış
