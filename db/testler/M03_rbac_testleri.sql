-- Modül M3 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Zekeriya

-- Deneme 1: Aynı rol kodunu ikinci kez ekleme -> roller_kod_key UNIQUE hatası
-- INSERT INTO Roller (kod, ad) VALUES ('SUPER_ADMIN', 'Mükerrer Admin');
-- Hata: ERROR: duplicate key value violates unique constraint "roller_kod_key"

-- Deneme 2: Aynı kullanıcı adını ikinci kez ekleme -> kullanicilar_kullanici_adi_key UNIQUE hatası
-- INSERT INTO Kullanicilar (isletme_id, kullanici_adi, email, sifre_hash, ad, soyad)
-- VALUES ((SELECT isletme_id FROM Isletmeler LIMIT 1), 'zekeriya.admin', 'farkli@ornek.com', 'hash', 'Test', 'Kullanıcı');
-- Hata: ERROR: duplicate key value violates unique constraint "kullanicilar_kullanici_adi_key"

-- Deneme 3: Var olmayan işletmeye kullanıcı ekleme -> kullanicilar_isletme_id_fkey FOREIGN KEY hatası
-- INSERT INTO Kullanicilar (isletme_id, kullanici_adi, email, sifre_hash, ad, soyad)
-- VALUES (99999, 'hayali.kullanici', 'hayali@ornek.com', 'hash', 'Hayali', 'Kişi');
-- Hata: ERROR: insert or update on table "kullanicilar" violates foreign key constraint "kullanicilar_isletme_id_fkey"

-- fn_kimlik_dogrula denemeleri
-- Ön koşul: db/04_fonksiyon_trigger/fn_kimlik_dogrula.sql ve M03_rbac_veri.sql yüklenmiş olmalıdır.
-- Not: Başarısız girişte hata mesajı çıkmaz, fonksiyon 0 satır döndürür ve son_giris değişmez.

-- Deneme 4: Doğru kullanıcı adı ve şifre -> giriş başarılı, son_giris güncellenir
-- SELECT * FROM fn_kimlik_dogrula('zekeriya.admin', 'Admin.Dev.2027');
-- Sonuç: 1 satır (Zekeriya, Tunga, {SUPER_ADMIN})

-- Deneme 5: Yanlış şifre
-- SELECT * FROM fn_kimlik_dogrula('zekeriya.admin', 'YanlisSifre');
-- Sonuç: 0 satır

-- Deneme 6: Olmayan kullanıcı -> yanlış şifreyle aynı sonuç, hangisi olduğu anlaşılmaz
-- SELECT * FROM fn_kimlik_dogrula('olmayan.kullanici', 'Admin.Dev.2027');
-- Sonuç: 0 satır

-- Deneme 7: Şifre doğru ama kullanıcı pasif (ROLLBACK ile geri alınır)
-- BEGIN;
-- UPDATE Kullanicilar SET aktif_mi = FALSE WHERE kullanici_adi = 'marmara.satinalma';
-- SELECT * FROM fn_kimlik_dogrula('marmara.satinalma', 'Satinalma.Dev.2027');
-- ROLLBACK;
-- Sonuç: 0 satır

-- Deneme 8: EXECUTE yetkisi verilmemiş rol fonksiyonu çağıramaz (ROLLBACK ile geri alınır)
-- BEGIN;
-- CREATE ROLE deneme_yetkisiz;
-- SET LOCAL ROLE deneme_yetkisiz;
-- SELECT * FROM fn_kimlik_dogrula('zekeriya.admin', 'Admin.Dev.2027');
-- ROLLBACK;
-- Hata: ERROR: permission denied for function fn_kimlik_dogrula

-- ============================================================================
-- Zk-06: uygulama rolü cari_app (db/05_yetkiler/yetkiler.sql)
-- Not: Denemeler BEGIN ... ROLLBACK içinde SET LOCAL ROLE cari_app ile uygulamanın yetkisiyle çalışır.
-- ============================================================================

-- Deneme 8 (Zk-06): Uygulamanın stok defterine doğrudan hareket yazması
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, miktar, sayim_detay_id, kullanici_id) VALUES (7, 4, 3, 10, 2, 1);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  permission denied for table stok_hareketleri
-- Tetiklenen Kısıt: yetki (cari_app'in Stok_Hareketleri üzerinde INSERT yetkisi yok)

-- Deneme 9 (Zk-06): Uygulamanın cari deftere doğrudan kayıt yazması
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, para_birimi_id, borc_tutari) VALUES (1, 2, 1, 100);
-- ROLLBACK;
-- Hata Mesajı: ERROR:  permission denied for table cari_hareketler
-- Tetiklenen Kısıt: yetki (cari_app'in Cari_Hareketler üzerinde INSERT yetkisi yok)

-- Deneme 10 (Zk-06): Şifre özetlerini okuma
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- SELECT kullanici_adi, sifre_hash FROM Kullanicilar;
-- ROLLBACK;
-- Hata Mesajı: ERROR:  permission denied for table kullanicilar
-- Tetiklenen Kısıt: yetki (Kullanicilar.sifre_hash sütununa SELECT verilmedi)

-- Deneme 11 (Zk-06): Sipariş toplamını elle değiştirme
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- UPDATE Siparisler SET genel_toplam = 1 WHERE siparis_no = 'SIP-2027-0002';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  permission denied for table siparisler
-- Tetiklenen Kısıt: yetki (genel_toplam sütununa UPDATE verilmedi; yalnızca trg_belge_toplam yazar)

-- Kontrol 1 (Zk-06): Aynı kullanıcı kendi bilgilerini (şifre hariç) okuyabilir
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- SELECT kullanici_adi, isletme_id FROM Kullanicilar ORDER BY kullanici_id;
-- ROLLBACK;
-- Sonuç: (zekeriya.admin, 1); (marmara.satinalma, 2)

-- Kontrol 2 (Zk-06): Defterlere yalnızca prosedür ve tetikleyici üzerinden yazılır: sp_stok_hareketi_yaz hareketi yazar,
--   sipariş kalemi eklenince trg_belge_toplam sipariş toplamını günceller
-- BEGIN;
-- SET LOCAL ROLE cari_app;
-- SET LOCAL app.kullanici_id = '1';
-- CALL sp_stok_hareketi_yaz(3, 4, NULL, 'GIRIS', 10, NULL, NULL);
-- INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, kdv_orani) VALUES ((SELECT siparis_id FROM Siparisler WHERE siparis_no = 'SIP-2027-0002'), 1, 1, 10, 10.00, 20);
-- SELECT (SELECT count(*) FROM Stok_Hareketleri), (SELECT genel_toplam FROM Siparisler WHERE siparis_no = 'SIP-2027-0002');
-- ROLLBACK;
-- Sonuç: (9, 13920.00)
