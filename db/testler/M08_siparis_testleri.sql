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
-- Detay: DETAIL:  Failing row contains (8, SIP-HATA-1, 1, 1, null, 1, 1, 1, 1, 1.0000, 2026-12-22 02:25:03.769751+03, 0.00, 1).
-- Tetiklenen Kısıt: chk_siparisler_alici_satici (CHECK alici <> satici)

-- Deneme 3 (Zk-M8): Teslimat adresi alıcıya değil satıcıya ait olan sipariş ekleme (bileşik FK)
-- INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, olusturan_id) VALUES ('SIP-HATA-2', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1));
-- Hata Mesajı: ERROR: insert or update on table "siparisler" violates foreign key constraint "fk_siparisler_teslimat_adres"
-- Detay: DETAIL:  Key (teslimat_adres_id, alici_isletme_id)=(3, 1) is not present in table "adresler".
-- Tetiklenen Kısıt: fk_siparisler_teslimat_adres (bileşik FOREIGN KEY (teslimat_adres_id, alici_isletme_id))

-- Deneme 4 (Zk-M8): Sıfır kur değeriyle sipariş ekleme
-- INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, kur_degeri, olusturan_id) VALUES ('SIP-HATA-3', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT adres_id FROM Adresler WHERE isletme_id = (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1) ORDER BY adres_id LIMIT 1), (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 0, (SELECT kullanici_id FROM Kullanicilar ORDER BY kullanici_id LIMIT 1));
-- Hata Mesajı: ERROR: new row for relation "siparisler" violates check constraint "chk_siparisler_kur"
-- Detay: DETAIL:  Failing row contains (10, SIP-HATA-3, 1, 2, null, 1, 1, 1, 1, 0.0000, 2026-12-22 02:25:03.77141+03, 0.00, 1).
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

-- trg_rezervasyon_bakiye (Zk-02): AKTIF rezervasyon toplamı Stok_Bakiyeleri.rezerve_miktar'a yansır

-- Kontrol 3 (Zk-02): Örnek veride SIP-2027-0001 sevk edildi: rezervasyon SEVK'e geçti, rezerve 0; fiziksel 1700 - 550 = 1150
-- SELECT fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar FROM Stok_Bakiyeleri WHERE lokasyon_id = (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101') AND lot_id = (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001');
-- Sonuç: (1150.000, 0.000, 1150.000)

-- Kontrol 4 (Zk-02): SIP-2027-0002 kalemi için 50 adet AKTIF rezervasyon rezerve miktarı artırır
-- BEGIN;
-- INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar) VALUES ((SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0002' ORDER BY sd.siparis_detay_id LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 50);
-- SELECT fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar FROM Stok_Bakiyeleri WHERE lokasyon_id = (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101') AND lot_id = (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001');
-- ROLLBACK;
-- Sonuç: (1150.000, 50.000, 1100.000)

-- Kontrol 5 (Zk-02): Rezervasyon SEVK olunca rezerve miktar düşer, fiziksel miktar değişmez (stok hareketle düşer)
-- BEGIN;
-- INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar) VALUES ((SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0002' ORDER BY sd.siparis_detay_id LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 50);
-- UPDATE Stok_Rezervasyonlari SET durum = 'SEVK' WHERE siparis_detay_id = (SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0002' ORDER BY sd.siparis_detay_id LIMIT 1);
-- SELECT fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar FROM Stok_Bakiyeleri WHERE lokasyon_id = (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101') AND lot_id = (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001');
-- ROLLBACK;
-- Sonuç: (1150.000, 0.000, 1150.000)

-- Deneme 9 (Zk-02): Fiziksel stoktan fazla rezervasyon (1150 fiziksel varken 1200)
-- INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar) VALUES ((SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0002' ORDER BY sd.siparis_detay_id LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-A010101'), (SELECT lot_id FROM Parti_Lotlar WHERE lot_no = 'LOT-2026-001'), 1200);
-- Hata Mesajı: ERROR:  new row for relation "stok_bakiyeleri" violates check constraint "chk_stok_bakiyeleri_rezerve_fiziksel"
-- Detay: DETAIL:  Failing row contains (1, 1, 2, 1, 1150.000, 1200.000, -50.000).
-- Tetiklenen Kısıt: chk_stok_bakiyeleri_rezerve_fiziksel (CHECK rezerve_miktar <= fiziksel_miktar), trg_rezervasyon_bakiye üzerinden

-- Deneme 10 (Zk-02): Stok bakiyesi olmayan raftan rezervasyon (eldiven S, GENEL lokasyonda stok yok)
-- INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, miktar) VALUES ((SELECT sd.siparis_detay_id FROM Siparis_Detaylari sd JOIN Siparisler s ON s.siparis_id = sd.siparis_id WHERE s.siparis_no = 'SIP-2027-0001' ORDER BY sd.siparis_detay_id OFFSET 1 LIMIT 1), (SELECT lokasyon_id FROM Depo_Lokasyonlari WHERE barkod = 'LOC-MRK-GENEL'), 10);
-- Hata Mesajı: ERROR:  Rezervasyon yapılamadı: varyant_id=1, lokasyon_id=1, lot_id=yok için stok bakiyesi yok
-- Tetiklenen Kısıt: trg_rezervasyon_bakiye (tetikleyici: rezervasyonun bakiye satırı yok)

-- vw_siparis_sevk_durumu (Zk-05): sipariş kalemi bazında sipariş, sevk edilen ve kalan miktar (temel birimde)

-- Kontrol 6 (Zk-05): SIP-2027-0001 iki kalemi tam sevk edildi, SIP-2027-0002 kalemi hiç sevk edilmedi
-- SELECT siparis_no, siparis_miktari, sevk_edilen_miktar, kalan_miktar FROM vw_siparis_sevk_durumu ORDER BY siparis_detay_id;
-- Sonuç: (SIP-2027-0001, 500.000, 500.000, 0.000); (SIP-2027-0001, 50.000, 50.000, 0.000); (SIP-2027-0002, 1000.000, 0, 1000.000)

-- Kontrol 7 (Zk-05): İptal edilen irsaliye sevk sayılmaz; SIP-2027-0001 kalemleri yeniden kalan miktara döner
-- BEGIN;
-- UPDATE Irsaliyeler SET durum = 'IPTAL' WHERE irsaliye_no = 'IRS-2027-000001';
-- SELECT siparis_no, sevk_edilen_miktar, kalan_miktar FROM vw_siparis_sevk_durumu WHERE siparis_no = 'SIP-2027-0001' ORDER BY siparis_detay_id;
-- ROLLBACK;
-- Sonuç: (SIP-2027-0001, 0, 500.000); (SIP-2027-0001, 0, 50.000)
