-- Modül M13 (Ödeme ve Finans, Tablo 84-88) Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Emin
-- Ön koşul: db/kur.sql, M01-M03 verileri ve M13_finans_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Em-03): Geçersiz IBAN biçimiyle banka hesabı ekleme
-- INSERT INTO Banka_Hesaplari (isletme_id, banka_id, para_birimi_id, iban, hesap_tipi) VALUES ((SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT banka_id FROM Bankalar ORDER BY banka_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 'TR12-HATALI-IBAN', 'VADESIZ');
-- Hata Mesajı: ERROR: new row for relation "banka_hesaplari" violates check constraint "chk_banka_hesaplari_iban"
-- Detay: DETAIL:  Failing row contains (3, 1, 1, 1, TR12-HATALI-IBAN, VADESIZ).
-- Tetiklenen Kısıt: chk_banka_hesaplari_iban (CHECK IBAN biçimi (regex))

-- Deneme 2 (Em-03): Geçersiz hesap_tipi ile banka hesabı ekleme
-- INSERT INTO Banka_Hesaplari (isletme_id, banka_id, para_birimi_id, iban, hesap_tipi) VALUES ((SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT banka_id FROM Bankalar ORDER BY banka_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 'TR640001200000000000000001', 'TASARRUF');
-- Hata Mesajı: ERROR: new row for relation "banka_hesaplari" violates check constraint "chk_banka_hesaplari_tip"
-- Detay: DETAIL:  Failing row contains (4, 1, 1, 1, TR640001200000000000000001, TASARRUF).
-- Tetiklenen Kısıt: chk_banka_hesaplari_tip (CHECK hesap_tipi IN ('VADESIZ','VADELI','DBS','POS'))

-- Deneme 3 (Em-03): Aynı kasa kodunu ikinci kez ekleme
-- INSERT INTO Kasalar (sube_id, para_birimi_id, kod, ad) VALUES ((SELECT sube_id FROM Isletme_Subeleri ORDER BY sube_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 'KASA-001', 'Mükerrer Kasa');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "kasalar_kod_key"
-- Detay: DETAIL:  Key (kod)=(KASA-001) already exists.
-- Tetiklenen Kısıt: kasalar_kod_key (UNIQUE kısıtı)

-- Deneme 4 (Em-03): Negatif valor_gun ile ödeme yöntemi ekleme
-- INSERT INTO Odeme_Yontemleri (kod, ad, valor_gun) VALUES ('NEGATIF_VALOR', 'Negatif Valörlü Yöntem', -1);
-- Hata Mesajı: ERROR: new row for relation "odeme_yontemleri" violates check constraint "chk_odeme_yontemleri_valor"
-- Detay: DETAIL:  Failing row contains (8, NEGATIF_VALOR, Negatif Valörlü Yöntem, f, -1).
-- Tetiklenen Kısıt: chk_odeme_yontemleri_valor (CHECK valor_gun >= 0)

-- Deneme 5 (Em-04): Bankası boş olan çek ekleme
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, alacakli_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi) VALUES ('CEK', 'PRT-HATA-1', 'CK-000001', NULL, (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 1000.00, '2027-01-05', '2027-02-05');
-- Hata Mesajı: ERROR: new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_cek_banka"
-- Detay: DETAIL:  Failing row contains (7, CEK, PRT-HATA-1, CK-000001, null, 1, 2, 1, 1000.00, 2027-01-05, 2027-02-05, PORTFOYDE).
-- Tetiklenen Kısıt: chk_cek_senetler_cek_banka (CHECK çekte banka zorunlu)

-- Deneme 6 (Em-04): Vade tarihi düzenleme tarihinden önce olan senet ekleme
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, kesideci_isletme_id, alacakli_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi) VALUES ('SENET', 'PRT-HATA-2', 'SN-000001', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 1000.00, '2027-03-01', '2027-02-01');
-- Hata Mesajı: ERROR: new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_vade"
-- Detay: DETAIL:  Failing row contains (8, SENET, PRT-HATA-2, SN-000001, null, 1, 2, 1, 1000.00, 2027-03-01, 2027-02-01, PORTFOYDE).
-- Tetiklenen Kısıt: chk_cek_senetler_vade (CHECK vade_tarihi >= duzenleme_tarihi)

-- Deneme 7 (Em-04): Ödeyen ve alan işletmesi aynı olan ödeme ekleme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi) VALUES ('ODM-HATA-1', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 100.00, '2027-01-10');
-- Hata Mesajı: ERROR: new row for relation "odemeler" violates check constraint "chk_odemeler_taraflar"
-- Detay: DETAIL:  Failing row contains (15, ODM-HATA-1, 1, 1, 2, 1, 1.0000, 100.00, 2027-01-10, null, null, null, null, null, null, ONAYLANDI).
-- Tetiklenen Kısıt: chk_odemeler_taraflar (CHECK odeyen <> alan)

-- Deneme 8 (Em-04): Sıfır tutarlı ödeme ekleme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi) VALUES ('ODM-HATA-2', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 0, '2027-01-10');
-- Hata Mesajı: ERROR: new row for relation "odemeler" violates check constraint "chk_odemeler_tutar"
-- Detay: DETAIL:  Failing row contains (16, ODM-HATA-2, 1, 2, 2, 1, 1.0000, 0.00, 2027-01-10, null, null, null, null, null, null, ONAYLANDI).
-- Tetiklenen Kısıt: chk_odemeler_tutar (CHECK tutar > 0)

-- ============================================================================
-- Em-07: Cari_Risk_Limitleri (93) Kısıt Denemeleri
-- ============================================================================

-- Deneme 9 (Em-07): Negatif açık hesap limiti girme
-- INSERT INTO Cari_Risk_Limitleri (alacakli_isletme_id, borclu_isletme_id, para_birimi_id, acik_hesap_limiti) VALUES (1, 2, 1, -5000.00);
-- Hata Mesajı: ERROR:  new row for relation "cari_risk_limitleri" violates check constraint "chk_cari_risk_acik_hesap"
-- Detay: DETAIL:  Failing row contains (4, 1, 2, 1, -5000.00, 0.00, -5000.00, t).
-- Tetiklenen Kısıt: chk_cari_risk_acik_hesap (CHECK acik_hesap_limiti >= 0)

-- Deneme 10 (Em-07): Alacaklı ve borçlu işletmeyi aynı girme
-- INSERT INTO Cari_Risk_Limitleri (alacakli_isletme_id, borclu_isletme_id, para_birimi_id, acik_hesap_limiti) VALUES (1, 1, 1, 10000.00);
-- Hata Mesajı: ERROR:  new row for relation "cari_risk_limitleri" violates check constraint "chk_cari_risk_farkli_taraf"
-- Detay: DETAIL:  Failing row contains (5, 1, 1, 1, 10000.00, 0.00, 10000.00, t).
-- Tetiklenen Kısıt: chk_cari_risk_farkli_taraf (CHECK alacakli_isletme_id <> borclu_isletme_id)

-- Deneme 11 (Em-07): Aynı firma çifti için ikinci risk limiti ekleme
-- INSERT INTO Cari_Risk_Limitleri (alacakli_isletme_id, borclu_isletme_id, para_birimi_id, acik_hesap_limiti) VALUES (1, 2, 1, 50000.00);
-- Hata Mesajı: ERROR:  duplicate key value violates unique constraint "uq_cari_risk_taraflar"
-- Detay: DETAIL:  Key (alacakli_isletme_id, borclu_isletme_id)=(1, 2) already exists.
-- Tetiklenen Kısıt: uq_cari_risk_taraflar (UNIQUE (alacakli_isletme_id, borclu_isletme_id))

-- ============================================================================
-- Sadeleştirme: çek/senet durumu ve tarafları, ödemenin çek/kasa/banka bağlantısı ve trg_odeme_kontrol
-- Ön koşul: db/04_fonksiyon_trigger/trg_odeme_kontrol.sql yüklenmiş olmalıdır.
-- ============================================================================

-- Deneme 12 (Sade-55): Listede olmayan durum (CIRO) ile çek ekleme
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, alacakli_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi, durum) VALUES ('CEK', 'PRT-HATA-3', 'CK-000003', (SELECT banka_id FROM Bankalar ORDER BY banka_id LIMIT 1), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 1000.00, '2027-01-05', '2027-02-05', 'CIRO');
-- Hata Mesajı: ERROR:  new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_durum"
-- Detay: DETAIL:  Failing row contains (9, CEK, PRT-HATA-3, CK-000003, 1, 1, 2, 1, 1000.00, 2027-01-05, 2027-02-05, CIRO).
-- Tetiklenen Kısıt: chk_cek_senetler_durum (CHECK durum IN ('PORTFOYDE','TAHSILDE','ODENDI','KARSILIKSIZ','IADE'))

-- Deneme 13 (Sade-55): Keşideci ile alacaklısı aynı işletme olan senet ekleme
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, alacakli_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi) VALUES ('SENET', 'PRT-HATA-4', 'SN-000004', NULL, (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 1000.00, '2027-01-05', '2027-02-05');
-- Hata Mesajı: ERROR:  new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_taraflar"
-- Detay: DETAIL:  Failing row contains (10, SENET, PRT-HATA-4, SN-000004, null, 1, 1, 1, 1000.00, 2027-01-05, 2027-02-05, PORTFOYDE).
-- Tetiklenen Kısıt: chk_cek_senetler_taraflar (CHECK alacakli_isletme_id <> kesideci_isletme_id)

-- Deneme 14 (Sade-55): Ödeyen tarafta hem kasa hem banka hesabı dolu ödeme ekleme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, odeyen_kasa_id, odeyen_banka_hesap_id) VALUES ('ODM-HATA-3', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, '2027-01-11', (SELECT kasa_id FROM Kasalar WHERE kod = 'KASA-001'), (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR330006100519786457841326'));
-- Hata Mesajı: ERROR:  new row for relation "odemeler" violates check constraint "chk_odemeler_odeyen_kaynak"
-- Detay: DETAIL:  Failing row contains (17, ODM-HATA-3, 1, 2, 1, 1, 1.0000, 100.00, 2027-01-11, null, null, 1, 1, null, null, ONAYLANDI).
-- Tetiklenen Kısıt: chk_odemeler_odeyen_kaynak (CHECK num_nonnulls(odeyen_kasa_id, odeyen_banka_hesap_id) <= 1)

-- Deneme 15 (Sade-55): Ödeyen banka hesabı olarak alan işletmenin hesabını seçme (bileşik FK)
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, odeyen_banka_hesap_id) VALUES ('ODM-HATA-4', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, '2027-01-11', (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR120006200000112345678901'));
-- Hata Mesajı: ERROR:  insert or update on table "odemeler" violates foreign key constraint "fk_odemeler_odeyen_banka"
-- Detay: DETAIL:  Key (odeyen_banka_hesap_id, odeyen_isletme_id)=(2, 1) is not present in table "banka_hesaplari".
-- Tetiklenen Kısıt: fk_odemeler_odeyen_banka (bileşik FOREIGN KEY (odeyen_banka_hesap_id, odeyen_isletme_id) → Banka_Hesaplari(banka_hesap_id, isletme_id))

-- Deneme 16 (Sade-55): Başka ödemede kullanılmış çeki ikinci kez kullanma
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, cek_senet_id) VALUES ('ODM-HATA-5', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'CEK'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 15000.00, '2027-01-11', (SELECT cek_senet_id FROM Cek_Senetler WHERE portfoy_no = 'PRT-2027-0001'));
-- Hata Mesajı: ERROR:  duplicate key value violates unique constraint "odemeler_cek_senet_id_key"
-- Detay: DETAIL:  Key (cek_senet_id)=(1) already exists.
-- Tetiklenen Kısıt: odemeler_cek_senet_id_key (UNIQUE cek_senet_id)

-- Deneme 17 (Sade-55): Çek yöntemiyle evraksız ödeme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi) VALUES ('ODM-HATA-6', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'CEK'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, '2027-01-11');
-- Hata Mesajı: ERROR:  CEK yöntemiyle yapılan ödemede cek_senet_id boş olamaz
-- Tetiklenen Kısıt: trg_odeme_kontrol (tetikleyici: yöntem çek/senet gerektiriyor, cek_senet_id boş)

-- Deneme 18 (Sade-55): Havale yöntemiyle senet bağlama
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, cek_senet_id) VALUES ('ODM-HATA-7', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 8000.00, '2027-01-11', (SELECT cek_senet_id FROM Cek_Senetler WHERE portfoy_no = 'PRT-2027-0002'));
-- Hata Mesajı: ERROR:  HAVALE_EFT yöntemi çek/senet almaz, cek_senet_id boş olmalı
-- Tetiklenen Kısıt: trg_odeme_kontrol (tetikleyici: yöntem çek/senet almıyor, cek_senet_id dolu)

-- Deneme 19 (Sade-55): Marmara'nın ödemesinde Anadolu'nun kasasını ödeyen kasa olarak seçme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, odeyen_kasa_id) VALUES ('ODM-HATA-8', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, '2027-01-11', (SELECT kasa_id FROM Kasalar WHERE kod = 'KASA-001'));
-- Hata Mesajı: ERROR:  Ödeyen kasası (kasa_id=1) ödeyen işletmeye (isletme_id=2) ait değil
-- Tetiklenen Kısıt: trg_odeme_kontrol (tetikleyici: kasa, şubesi üzerinden başka işletmeye ait)

-- Deneme 20 (Sade-55): USD ödemeyi TRY banka hesabından yapma
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, kur_degeri, tutar, odeme_tarihi, odeyen_banka_hesap_id) VALUES ('ODM-HATA-9', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'HAVALE_EFT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'USD'), 35.0000, 100.00, '2027-01-11', (SELECT banka_hesap_id FROM Banka_Hesaplari WHERE iban = 'TR330006100519786457841326'));
-- Hata Mesajı: ERROR:  Ödeyen banka hesabının (banka_hesap_id=1) para birimi ödemenin para birimiyle aynı değil
-- Tetiklenen Kısıt: trg_odeme_kontrol (tetikleyici: hesap para birimi ödeme para birimiyle aynı değil)

-- Kontrol 1 (Sade-55): Anadolu'nun kasasına TRY nakit tahsilat kabul ediliyor (kasa alan işletmeye ait, para birimi aynı)
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, alan_kasa_id) VALUES ('ODM-2027-0099', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 250.00, '2027-01-12', (SELECT kasa_id FROM Kasalar WHERE kod = 'KASA-001')) RETURNING odeme_no, alan_kasa_id;
-- Sonuç: (ODM-2027-0099, 1)

-- Kontrol 2 (Sade-55): Senetle yapılan ödeme kabul ediliyor (senedin yöntemi uyumlu)
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi, cek_senet_id) VALUES ('ODM-2027-0098', (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '9876543210'), (SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'SENET'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 8000.00, '2027-01-12', (SELECT cek_senet_id FROM Cek_Senetler WHERE portfoy_no = 'PRT-2027-0002')) RETURNING odeme_no, cek_senet_id;
-- Sonuç: (ODM-2027-0098, 2)

 -- =====================================================================
-- Tablo 90: Odeme_Kapatmalari ve trg_odeme_kapatma_kontrol Testleri (Em-11)
-- Not: Faturalar'da genel_toplam trg_belge_toplam (Zk-01) sonrası dolacak.
--      Aşağıdaki denemeler yerel test içindir; gerçek hata metnini yorum olarak ekle.
-- =====================================================================

-- Test 1: Sıfır veya negatif kapatma tutarı (chk_odeme_kapatmalari_tutar beklenir)
INSERT INTO Odeme_Kapatmalari (odeme_id, fatura_id, tutar)
VALUES (
    (SELECT odeme_id FROM Odemeler ORDER BY odeme_id LIMIT 1),
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    -50.00
);

-- Test 2: Fatura genel toplamını aşma (trg_odeme_kapatma_kontrol beklenir)
INSERT INTO Odeme_Kapatmalari (odeme_id, fatura_id, tutar)
VALUES (
    (SELECT odeme_id FROM Odemeler ORDER BY odeme_id LIMIT 1),
    (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'),
    9999999.00
);

-- Test 1 & Test 2 çıktısı (BEFORE INSERT tetikleyicisi CHECK kısıtından önce çalıştı ve taraf uyumsuzluğunu yakaladı):
-- ERROR:  Taraf uyumsuzluğu: Ödeyen (1) fatura alıcısı (2) ve alan (2) fatura düzenleyeni (1) olmalıdır.
-- CONTEXT:  PL/pgSQL function fn_odeme_kapatma_kontrol() line 26 at RAISE

-- =====================================================================
-- Tablo 92: Cari_Hareketler Hatalı Giriş Testleri (Em-10)
-- Not: Her sorgu tek tek çalıştırılıp PostgreSQL'in gerçek hata metni
--      yorum satırı olarak altına yapıştırılır.
-- =====================================================================

-- Test 1: Alacaklı ve borçlu aynı işletme (chk_cari_hareketler_taraflar_farkli beklenir)
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, para_birimi_id, borc_tutari, alacak_tutari
) VALUES (
    1, 1, (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, 0.00
);

-- Test 2: Hem borç hem alacak dolu (chk_cari_hareketler_borc_veya_alacak beklenir)
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, para_birimi_id, borc_tutari, alacak_tutari
) VALUES (
    1, 2, (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, 50.00
);

-- Test 3: Hem fatura_id hem odeme_id dolu (chk_cari_hareketler_tek_belge beklenir)
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, fatura_id, odeme_id, para_birimi_id, borc_tutari, alacak_tutari
) VALUES (
    1, 2,
    (SELECT fatura_id FROM Faturalar ORDER BY fatura_id LIMIT 1),
    (SELECT odeme_id FROM Odemeler ORDER BY odeme_id LIMIT 1),
    (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
    100.00, 0.00
);

-- Test 4: Negatif kur değeri (chk_cari_hareketler_kur_degeri beklenir)
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, para_birimi_id, borc_tutari, alacak_tutari, kur_degeri
) VALUES (
    1, 2, (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 100.00, 0.00, -1.0000
);

-- Test 5a (önce geçerli kayıt): Aynı fatura için ilk kayıt
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi, para_birimi_id, borc_tutari, alacak_tutari
) VALUES (
    1, 2,
    (SELECT fatura_id FROM Faturalar ORDER BY fatura_id LIMIT 1),
    FALSE,
    (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
    500.00, 0.00
);

-- Test 5b: Aynı fatura ve aynı ters_kayit_mi ikinci kez (uq_cari_hareketler_fatura_ters beklenir)
INSERT INTO Cari_Hareketler (
    alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi, para_birimi_id, borc_tutari, alacak_tutari
) VALUES (
    1, 2,
    (SELECT fatura_id FROM Faturalar ORDER BY fatura_id LIMIT 1),
    FALSE,
    (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'),
    500.00, 0.00
);

-- Test 1 çıktısı:
-- ERROR:  new row for relation "cari_hareketler" violates check constraint "chk_cari_hareketler_taraflar_farkli"

-- Test 2 çıktısı:
-- ERROR:  new row for relation "cari_hareketler" violates check constraint "chk_cari_hareketler_borc_veya_alacak"

-- Test 3 çıktısı:
-- ERROR:  new row for relation "cari_hareketler" violates check constraint "chk_cari_hareketler_tek_belge"

-- Test 4 çıktısı:
-- ERROR:  new row for relation "cari_hareketler" violates check constraint "chk_cari_hareketler_kur_degeri"

-- Test 5b çıktısı:
-- ERROR:  duplicate key value violates unique constraint "uq_cari_hareketler_fatura_ters"
-- DETAIL:  Key (fatura_id, ters_kayit_mi)=(1, f) already exists.

-- =====================================================================
-- Em-12: vw_cari_bakiye, vw_cari_risk_durumu ve trg_cari_risk_kontrol Testi
-- =====================================================================

-- Test: Risk limitini aşan sipariş tutarı (trg_cari_risk_kontrol beklenir)
UPDATE Siparisler
   SET genel_toplam = 999999.00
 WHERE siparis_id = (
     SELECT siparis_id FROM Siparisler
      WHERE (satici_isletme_id = 1 AND alici_isletme_id = 2)
         OR (satici_isletme_id = 2 AND alici_isletme_id = 1)
      ORDER BY siparis_id LIMIT 1
 );
-- ERROR:  Cari risk limiti aşıldı: Mevcut bakiye (25500.00) + sipariş tutarı (999999.00) = 1025499.00, toplam limit = 400000.00.
-- CONTEXT:  PL/pgSQL function fn_cari_risk_kontrol() line 33 at RAISE


-- ============================================================================
-- Zk-04: trg_fatura_onay_cari ve trg_odeme_cari (cari defterine yazan tetikleyiciler)
-- Ön koşul: M12_fatura_veri.sql (FTR2026000001 onaylı, FTR2026000002 taslak) yüklenmiş olmalıdır.
-- ============================================================================

-- Kontrol 3 (Zk-04): Onaylı fatura cariye tek borç kaydı olarak yazıldı (alacaklı, borçlu, borç, alacak, ters mi)
-- SELECT alacakli_isletme_id, borclu_isletme_id, borc_tutari, alacak_tutari, ters_kayit_mi FROM Cari_Hareketler WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001');
-- Sonuç: (1, 2, 4650.00, 0.00, false)

-- Kontrol 4 (Zk-04): Onaylı havale ödemesi parayı alan ile ödeyen arasına alacak kaydı açtı; IPTAL eklenen ödeme cariye yazılmadı
-- SELECT o.odeme_no, c.alacakli_isletme_id, c.borclu_isletme_id, c.alacak_tutari FROM Odemeler o LEFT JOIN Cari_Hareketler c ON c.odeme_id = o.odeme_id WHERE o.odeme_no IN ('ODM-2027-0001', 'ODM-2027-0003') ORDER BY o.odeme_no;
-- Sonuç: (ODM-2027-0001, 2, 1, 7000.00); (ODM-2027-0003, NULL, NULL, NULL)

-- Kontrol 5 (Zk-04): Onaylı fatura iptal edilince ters kayıt yazılır, faturanın cari etkisi sıfırlanır
-- BEGIN;
-- UPDATE Faturalar SET durum = 'IPTAL' WHERE fatura_no = 'FTR2026000001';
-- SELECT count(*), SUM(borc_tutari - alacak_tutari) FROM Cari_Hareketler WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001');
-- ROLLBACK;
-- Sonuç: (2, 0.00)

-- Kontrol 6 (Zk-04): Onaylı ödeme iptal edilince ters kayıt (borç) yazılır, ödemenin cari etkisi sıfırlanır
-- BEGIN;
-- UPDATE Odemeler SET durum = 'IPTAL' WHERE odeme_no = 'ODM-2027-0001';
-- SELECT count(*), SUM(borc_tutari - alacak_tutari) FROM Cari_Hareketler WHERE odeme_id = (SELECT odeme_id FROM Odemeler WHERE odeme_no = 'ODM-2027-0001');
-- ROLLBACK;
-- Sonuç: (2, 0.00)

-- Kontrol 7 (Zk-04): Taslak fatura cariye yazılmaz
-- SELECT count(*) FROM Cari_Hareketler WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000002');
-- Sonuç: 0

-- Deneme 21 (Zk-04): Onaylı faturayı taslağa döndürme
-- UPDATE Faturalar SET durum = 'TASLAK' WHERE fatura_no = 'FTR2026000001';
-- Hata Mesajı: ERROR:  Onaylanmış fatura (FTR2026000001) taslağa döndürülemez; iptal edilip yeniden kesilmelidir
-- Tetiklenen Kısıt: trg_fatura_onay_cari (tetikleyici: onaylı fatura geri açılamaz)

-- Deneme 22 (Zk-04): İptal edilmiş ödemeyi yeniden onaylama
-- UPDATE Odemeler SET durum = 'ONAYLANDI' WHERE odeme_no = 'ODM-2027-0003';
-- Hata Mesajı: ERROR:  İptal edilmiş ödeme (ODM-2027-0003) yeniden onaylanamaz; yeni ödeme girilmelidir
-- Tetiklenen Kısıt: trg_odeme_cari (tetikleyici: iptal edilmiş ödeme yeniden onaylanamaz)

-- Deneme 23 (Zk-04): Aynı faturanın cariye elle ikinci kez yazılması
-- INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, fatura_id, para_birimi_id, borc_tutari) VALUES (1, 2, (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000001'), 1, 4650.00);
-- Hata Mesajı: ERROR:  duplicate key value violates unique constraint "uq_cari_hareketler_fatura_ters"
-- Detay: DETAIL:  Key (fatura_id, ters_kayit_mi)=(1, f) already exists.
-- Tetiklenen Kısıt: uq_cari_hareketler_fatura_ters (UNIQUE fatura_id, ters_kayit_mi)

-- Deneme 24 (Zk-04): Kalemsiz faturayı onaylama
-- BEGIN;
-- DELETE FROM Fatura_Detaylari WHERE fatura_id = (SELECT fatura_id FROM Faturalar WHERE fatura_no = 'FTR2026000002');
-- UPDATE Faturalar SET durum = 'ONAYLANDI' WHERE fatura_no = 'FTR2026000002';
-- ROLLBACK;
-- Hata Mesajı: ERROR:  Fatura (FTR2026000002) onaylanamadı: kalemi yok ya da toplamı sıfır
-- Tetiklenen Kısıt: trg_fatura_onay_cari (tetikleyici: toplamı sıfır olan fatura onaylanamaz)

-- ============================================================================
-- Yo-18: sp_odeme_kaydet (ödeme ve fatura kapatmaları tek transaction'da)
-- Not: CALL argümanında alt sorgu kullanılamadığı için temiz kurulumdaki kimlikler yazılır:
--      işletme 1 = Anadolu, 2 = Marmara; yöntem 2 = NAKIT, 6 = SENET; para birimi 1 = TRY, 2 = USD; kasa 1 = KASA-001;
--      fatura 1 = FTR2026000001 (onaylı, 4650,00), fatura 2 = FTR2026000002 (taslak, 960,00); senet 2 = PRT-2027-0002.
-- ============================================================================

-- Kontrol 8 (Yo-18): Marmara 5000 TL nakit öder, bir ödeme iki faturayı kapatır: ilki tamamen, ikincisi 350 TL kısmen
-- BEGIN;
-- UPDATE Odemeler SET durum = 'IPTAL' WHERE odeme_no = 'ODM-2027-0004';  -- örnek verideki kapatmalar hesaba girmesin (iptal ödeme sayılmaz)
-- UPDATE Faturalar SET durum = 'ONAYLANDI' WHERE fatura_no = 'FTR2026000002';
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 5000, p_odeme_tarihi => '2027-02-01', p_fatura_idler => ARRAY[1, 2], p_kapatma_tutarlari => ARRAY[4650, 350], p_alan_kasa_id => 1);
-- SELECT fatura_no, odenen_tutar, kalan_tutar, odeme_durumu FROM vw_fatura_odeme_durumu WHERE fatura_no IN ('FTR2026000001', 'FTR2026000002') ORDER BY fatura_no;
-- ROLLBACK;
-- Sonuç: (FTR2026000001, 4650.00, 0.00, KAPALI); (FTR2026000002, 350.00, 610.00, KISMI)

-- Kontrol 9 (Yo-18): Ödemenin cari kaydını trg_odeme_cari tek satır alacak olarak açar
-- BEGIN;
-- UPDATE Odemeler SET durum = 'IPTAL' WHERE odeme_no = 'ODM-2027-0004';  -- örnek verideki kapatmalar hesaba girmesin (iptal ödeme sayılmaz)
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 4650, p_odeme_tarihi => '2027-02-01', p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[4650], p_alan_kasa_id => 1);
-- SELECT alacakli_isletme_id, borclu_isletme_id, borc_tutari, alacak_tutari FROM Cari_Hareketler WHERE odeme_id = (SELECT max(odeme_id) FROM Odemeler);
-- ROLLBACK;
-- Sonuç: (1, 2, 0.00, 4650.00)

-- Kontrol 10 (Yo-18): Kapatma reddedilince ödeme de kaydedilmez (yarım kayıt kalmaz)
-- BEGIN;
-- DO $$ DECLARE v_id INT; BEGIN CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 9000, p_odeme_tarihi => '2027-02-01', p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[9000], p_alan_kasa_id => 1, p_dekont_no => 'DKT-DENEME', p_odeme_id => v_id); EXCEPTION WHEN raise_exception THEN NULL; END $$;
-- SELECT count(*) FROM Odemeler WHERE dekont_no = 'DKT-DENEME';
-- ROLLBACK;
-- Sonuç: 0

-- Kontrol 11 (Yo-18): Senetle ve faturaya bağlanmadan (avans) ödeme kaydedilir
-- BEGIN;
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 6, p_para_birimi_id => 1, p_tutar => 8000, p_odeme_tarihi => '2027-02-01', p_cek_senet_id => 2);
-- SELECT tutar, cek_senet_id, durum, (SELECT count(*) FROM Odeme_Kapatmalari k WHERE k.odeme_id = o.odeme_id) AS kapatma FROM Odemeler o ORDER BY odeme_id DESC LIMIT 1;
-- ROLLBACK;
-- Sonuç: (8000.00, 2, ONAYLANDI, 0)

-- Deneme 25 (Yo-18): Kapatma toplamı ödeme tutarından büyük
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 1000, p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[1500], p_alan_kasa_id => 1);
-- Hata Mesajı: ERROR:  Kapatma toplamı (1500) ödeme tutarını (1000) aşamaz
-- Tetiklenen Kısıt: sp_odeme_kaydet (prosedür: kapatma toplamı ödeme tutarını aşamaz)

-- Deneme 26 (Yo-18): Faturanın tutarından fazlasını kapatma
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 9000, p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[9000], p_alan_kasa_id => 1);
-- Hata Mesajı: ERROR:  Fatura tutarı aşıldı: Kapatma toplamı (13650.00) fatura genel toplamını (4650.00) geçemez.
-- (Örnek verideki ODM-2027-0004 bu faturayı zaten 4650 ile kapatmış: 4650 + 9000 = 13650.)
-- Tetiklenen Kısıt: trg_odeme_kapatma_kontrol (tetikleyici: kapatma toplamı fatura tutarını aşamaz)

-- Deneme 27 (Yo-18): Taslak faturayı kapatma (cariye henüz yazılmamış borç)
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 960, p_fatura_idler => ARRAY[2], p_kapatma_tutarlari => ARRAY[960], p_alan_kasa_id => 1);
-- Hata Mesajı: ERROR:  Fatura (fatura_id=2) kapatılamaz: onaylı bir fatura olmalı ve para birimi ödemeyle aynı olmalı
-- Tetiklenen Kısıt: sp_odeme_kaydet (prosedür: yalnızca onaylı fatura kapatılır)

-- Deneme 28 (Yo-18): Dolar ödemesiyle TL faturayı kapatma
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 2, p_tutar => 100, p_odeme_tarihi => '2027-02-01', p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[100]);
-- Hata Mesajı: ERROR:  Fatura (fatura_id=1) kapatılamaz: onaylı bir fatura olmalı ve para birimi ödemeyle aynı olmalı
-- Tetiklenen Kısıt: sp_odeme_kaydet (prosedür: fatura ve ödeme aynı para biriminde olmalı)

-- Deneme 29 (Yo-18): Faturanın düzenleyenine değil alıcısına ödeme yaparak faturayı kapatma
-- CALL sp_odeme_kaydet(p_odeyen_id => 1, p_alan_id => 2, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 100, p_fatura_idler => ARRAY[1], p_kapatma_tutarlari => ARRAY[100]);
-- Hata Mesajı: ERROR:  Taraf uyumsuzluğu: Ödeyen (1) fatura alıcısı (2) ve alan (2) fatura düzenleyeni (1) olmalıdır.
-- Tetiklenen Kısıt: trg_odeme_kapatma_kontrol (tetikleyici: ödeyen faturanın alıcısı, alan düzenleyeni olmalı)

-- Deneme 30 (Yo-18): Senet yöntemiyle evrak vermeden ödeme
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 6, p_para_birimi_id => 1, p_tutar => 8000);
-- Hata Mesajı: ERROR:  SENET yöntemiyle yapılan ödemede cek_senet_id boş olamaz
-- Tetiklenen Kısıt: trg_odeme_kontrol (tetikleyici: yöntem çek/senet gerektiriyor, cek_senet_id boş)

-- Deneme 31 (Yo-18): İki fatura için tek kapatma tutarı verme
-- CALL sp_odeme_kaydet(p_odeyen_id => 2, p_alan_id => 1, p_yontem_id => 2, p_para_birimi_id => 1, p_tutar => 5000, p_fatura_idler => ARRAY[1, 2], p_kapatma_tutarlari => ARRAY[4650], p_alan_kasa_id => 1);
-- Hata Mesajı: ERROR:  Her fatura için bir kapatma tutarı verilmeli (fatura: 2, tutar: 1)
-- Tetiklenen Kısıt: sp_odeme_kaydet (prosedür: fatura ve tutar dizileri aynı uzunlukta olmalı)

-- trg_defter_degistirilemez Cari_Hareketler'e bağlandı (Zk-08)

-- Deneme 32 (Zk-08): Cari defter satırının tutarını değiştirme
-- UPDATE Cari_Hareketler SET borc_tutari = 1 WHERE cari_hareket_id = (SELECT MIN(cari_hareket_id) FROM Cari_Hareketler);
-- Hata Mesajı: ERROR:  cari_hareketler tablosunda UPDATE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.
-- Tetiklenen Kısıt: trg_defter_degistirilemez (tetikleyici: defter satırı değiştirilemez)

-- Deneme 33 (Zk-08): Cari defter satırını silme
-- DELETE FROM Cari_Hareketler WHERE cari_hareket_id = (SELECT MIN(cari_hareket_id) FROM Cari_Hareketler);
-- Hata Mesajı: ERROR:  cari_hareketler tablosunda DELETE işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.
-- Tetiklenen Kısıt: trg_defter_degistirilemez (tetikleyici: defter satırı değiştirilemez)

-- Kontrol 12 (Zk-08): Düzeltme ters kayıtla yapılır: onaylı FTR2026000001 iptal edilince borcu kapatan tek ters kayıt eklenir, ilk kayıt aynen durur
-- BEGIN;
-- SET LOCAL app.kullanici_id = '1';
-- UPDATE Faturalar SET durum = 'IPTAL' WHERE fatura_no = 'FTR2026000001';
-- SELECT c.ters_kayit_mi, c.borc_tutari, c.alacak_tutari FROM Cari_Hareketler c JOIN Faturalar f ON f.fatura_id = c.fatura_id WHERE f.fatura_no = 'FTR2026000001' ORDER BY c.cari_hareket_id;
-- ROLLBACK;
-- Sonuç: (false, 4650.00, 0.00); (true, 0.00, 4650.00)
