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
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi) VALUES ('CEK', 'PRT-HATA-1', 'CK-000001', NULL, (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 1000.00, '2027-01-05', '2027-02-05');
-- Hata Mesajı: ERROR: new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_cek_banka"
-- Detay: DETAIL:  Failing row contains (3, CEK, PRT-HATA-1, CK-000001, null, 1, 1, 1000.00, 2027-01-05, 2027-02-05).
-- Tetiklenen Kısıt: chk_cek_senetler_cek_banka (CHECK çekte banka zorunlu)

-- Deneme 6 (Em-04): Vade tarihi düzenleme tarihinden önce olan senet ekleme
-- INSERT INTO Cek_Senetler (evrak_tipi, portfoy_no, seri_no, kesideci_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi) VALUES ('SENET', 'PRT-HATA-2', 'SN-000001', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 1000.00, '2027-03-01', '2027-02-01');
-- Hata Mesajı: ERROR: new row for relation "cek_senetler" violates check constraint "chk_cek_senetler_vade"
-- Detay: DETAIL:  Failing row contains (4, SENET, PRT-HATA-2, SN-000001, null, 1, 1, 1000.00, 2027-03-01, 2027-02-01).
-- Tetiklenen Kısıt: chk_cek_senetler_vade (CHECK vade_tarihi >= duzenleme_tarihi)

-- Deneme 7 (Em-04): Ödeyen ve alan işletmesi aynı olan ödeme ekleme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi) VALUES ('ODM-HATA-1', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 100.00, '2027-01-10');
-- Hata Mesajı: ERROR: new row for relation "odemeler" violates check constraint "chk_odemeler_taraflar"
-- Detay: DETAIL:  Failing row contains (4, ODM-HATA-1, 1, 1, 2, 1, 1.0000, 100.00, 2027-01-10, null, ONAYLANDI).
-- Tetiklenen Kısıt: chk_odemeler_taraflar (CHECK odeyen <> alan)

-- Deneme 8 (Em-04): Sıfır tutarlı ödeme ekleme
-- INSERT INTO Odemeler (odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, tutar, odeme_tarihi) VALUES ('ODM-HATA-2', (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id LIMIT 1), (SELECT isletme_id FROM Isletmeler ORDER BY isletme_id OFFSET 1 LIMIT 1), (SELECT yontem_id FROM Odeme_Yontemleri WHERE kod = 'NAKIT'), (SELECT para_birimi_id FROM Para_Birimleri ORDER BY para_birimi_id LIMIT 1), 0, '2027-01-10');
-- Hata Mesajı: ERROR: new row for relation "odemeler" violates check constraint "chk_odemeler_tutar"
-- Detay: DETAIL:  Failing row contains (5, ODM-HATA-2, 1, 2, 2, 1, 1.0000, 0.00, 2027-01-10, null, ONAYLANDI).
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
