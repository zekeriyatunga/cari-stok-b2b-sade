-- Modül M4 Kısıt Doğrulama Denemeleri (Hatalı INSERT Senaryoları)
-- Sahibi: Yoldas
-- Ön koşul: db/kur.sql, M01-M03 verileri ve M04_katalog_veri.sql yüklenmiş olmalıdır.
-- Not: Her hatalı INSERT tek tek çalıştırılmış, alınan PostgreSQL hata mesajı ve ilgili kısıt altına yorum olarak eklenmiştir.

-- Deneme 1 (Yo-01): Vergi_Tanimlari için listede olmayan vergi_tipi (OTV) ekleme
-- INSERT INTO Vergi_Tanimlari (vergi_tipi, kod, ad) VALUES ('OTV', 'OTV_GENEL', 'Özel Tüketim Vergisi');
-- Hata Mesajı: ERROR: new row for relation "vergi_tanimlari" violates check constraint "chk_vergi_tanimlari_tip"
-- Detay: Failing row contains (5, OTV, OTV_GENEL, Özel Tüketim Vergisi).
-- Tetiklenen Kısıt: chk_vergi_tanimlari_tip (CHECK vergi_tipi IN ('KDV','TEVKIFAT') kısıtı)

-- Deneme 2 (Yo-01): Birimler için aynı kod değerini (ADET) ikinci kez ekleme
-- INSERT INTO Birimler (kod, ad, unece_kodu, kesirli_mi) VALUES ('ADET', 'Adet Tekrar', 'C62', FALSE);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "birimler_kod_key"
-- Detay: Key (kod)=(ADET) already exists.
-- Tetiklenen Kısıt: birimler_kod_key (UNIQUE kısıtı)

-- Deneme 3 (Yo-02): Kendi kendisinin üst kategorisi olan kategori ekleme (kimlik elle verildi)
-- INSERT INTO Kategoriler (kategori_id, ust_kategori_id, kod, ad) VALUES (999, 999, 'DONGU-1', 'Kendi Kendisinin Üstü');
-- Hata Mesajı: ERROR: new row for relation "kategoriler" violates check constraint "chk_kategoriler_kendi_ustu"
-- Detay: Failing row contains (999, 999, DONGU-1, Kendi Kendisinin Üstü, f, f).
-- Tetiklenen Kısıt: chk_kategoriler_kendi_ustu (CHECK ust_kategori_id <> kategori_id kısıtı)

-- Deneme 4 (Yo-02): Aynı kod değeriyle (MEDIKAL) ikinci bir kategori ekleme
-- INSERT INTO Kategoriler (ust_kategori_id, kod, ad) VALUES (NULL, 'MEDIKAL', 'Aynı Kodlu İkinci Kategori');
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "kategoriler_kod_key"
-- Detay: Key (kod)=(MEDIKAL) already exists.
-- Tetiklenen Kısıt: kategoriler_kod_key (UNIQUE kısıtı)

-- Deneme 5 (Yo-02): Markalar için var olmayan mensei_ulke_id ile kayıt ekleme
-- INSERT INTO Markalar (kod, ad, mensei_ulke_id) VALUES ('HATA-MARKA', 'Olmayan Ülkeli Marka', 999);
-- Hata Mesajı: ERROR: insert or update on table "markalar" violates foreign key constraint "markalar_mensei_ulke_id_fkey"
-- Detay: Key (mensei_ulke_id)=(999) is not present in table "ulkeler".
-- Tetiklenen Kısıt: markalar_mensei_ulke_id_fkey (FOREIGN KEY kısıtı)

-- Deneme 6 (Yo-04): Negatif liste fiyatlı varyant ekleme
-- INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, varyant_adi, liste_fiyati) VALUES ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'ELD-NTR-001-HATA', 'Negatif Fiyatlı Varyant', -5.00);
-- Hata Mesajı: ERROR: new row for relation "urun_varyantlari" violates check constraint "chk_urun_varyantlari_fiyat"
-- Detay: Failing row contains (9, 1, 1, ELD-NTR-001-HATA, null, Negatif Fiyatlı Varyant, -5.00, t).
-- Tetiklenen Kısıt: chk_urun_varyantlari_fiyat (CHECK liste_fiyati >= 0 kısıtı)

-- Deneme 7 (Yo-04): Aynı sku değerini (ELD-NTR-001-S) ikinci kez ekleme
-- INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, varyant_adi, liste_fiyati) VALUES ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'ELD-NTR-001-S', 'Aynı SKU Denemesi', 14.50);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "urun_varyantlari_sku_key"
-- Detay: Key (sku)=(ELD-NTR-001-S) already exists.
-- Tetiklenen Kısıt: urun_varyantlari_sku_key (UNIQUE kısıtı)

-- Deneme 8 (Yo-04): Listede olmayan urun_tipi (HIZMET) ile ürün ekleme
-- INSERT INTO Urunler (tanimlayan_isletme_id, kategori_id, temel_birim_id, kdv_vergi_id, urun_kodu, ad, urun_tipi) VALUES ((SELECT isletme_id FROM Isletmeler WHERE vergi_no = '1234567890'), (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), (SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV10'), 'HATA-001', 'Geçersiz Tipli Ürün', 'HIZMET');
-- Hata Mesajı: ERROR: new row for relation "urunler" violates check constraint "chk_urunler_tip"
-- Detay: Failing row contains (4, 1, 3, null, 1, 2, HATA-001, Geçersiz Tipli Ürün, null, HIZMET, t).
-- Tetiklenen Kısıt: chk_urunler_tip (CHECK urun_tipi IN ('TICARI','HAMMADDE','YARI_MAMUL','MAMUL','SET') kısıtı)

-- Deneme 9 (Yo-04): Aynı ürüne aynı varyant_adi (S Beden) ile ikinci varyant ekleme
-- INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, varyant_adi, liste_fiyati) VALUES ((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT para_birimi_id FROM Para_Birimleri WHERE kod_iso = 'TRY'), 'ELD-NTR-001-S2', 'S Beden', 14.50);
-- Hata Mesajı: ERROR: duplicate key value violates unique constraint "uq_urun_varyantlari_urun_ad"
-- Detay: Key (urun_id, varyant_adi)=(1, S Beden) already exists.
-- Tetiklenen Kısıt: uq_urun_varyantlari_urun_ad (UNIQUE(urun_id, varyant_adi) tablo kısıtı)

-- Deneme 10 (Yo-03): KDV %20 için mevcut süresiz dönemle çakışan ikinci bir dönem ekleme
-- INSERT INTO Vergi_Oran_Donemleri (vergi_id, oran_yuzde, baslangic, bitis) VALUES ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'), 19.00, '2024-01-01', '2024-12-31');
-- Hata Mesajı: ERROR: conflicting key value violates exclusion constraint "ex_vergi_oran_donemleri_cakisma"
-- Detay: Key (vergi_id, daterange(baslangic, bitis, '[]'::text))=(3, [2024-01-01,2025-01-01)) conflicts with existing key (vergi_id, daterange(baslangic, bitis, '[]'::text))=(3, [2023-07-10,)).
-- Tetiklenen Kısıt: ex_vergi_oran_donemleri_cakisma (EXCLUDE USING gist: aynı vergi_id ve çakışan daterange)

-- Deneme 11 (Yo-03): Bitiş tarihi başlangıçtan önce olan dönem ekleme
-- INSERT INTO Vergi_Oran_Donemleri (vergi_id, oran_yuzde, baslangic, bitis) VALUES ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV1'), 1.00, '2030-01-01', '2029-12-31');
-- Hata Mesajı: ERROR: new row for relation "vergi_oran_donemleri" violates check constraint "chk_vergi_oran_donemleri_tarih"
-- Detay: Failing row contains (8, 1, 1.00, 2030-01-01, 2029-12-31).
-- Tetiklenen Kısıt: chk_vergi_oran_donemleri_tarih (CHECK bitis IS NULL OR bitis >= baslangic kısıtı)

-- Deneme 12 (Yo-03): 100'den büyük oran (120) ekleme
-- INSERT INTO Vergi_Oran_Donemleri (vergi_id, oran_yuzde, baslangic, bitis) VALUES ((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'TEV_7_10'), 120.00, '2031-01-01', '2031-12-31');
-- Hata Mesajı: ERROR: new row for relation "vergi_oran_donemleri" violates check constraint "chk_vergi_oran_donemleri_oran"
-- Detay: Failing row contains (9, 4, 120.00, 2031-01-01, 2031-12-31).
-- Tetiklenen Kısıt: chk_vergi_oran_donemleri_oran (CHECK oran_yuzde 0 ile 100 arası kısıtı)

-- Deneme 13 (Yo-06): İki değer sütunu (metin ve sayı) aynı anda dolu özellik değeri ekleme
-- INSERT INTO Varyant_Ozellik_Degerleri (varyant_id, ozellik_id, deger_metin, deger_sayi) VALUES ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'STERIL_MI'), 'Evet', 1);
-- Hata Mesajı: ERROR: Özellik 2 tipi MANTIKSAL ama METIN değeri girildi
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (Yo-10 ile eklenen tetikleyici CHECK'ten önce çalışıyor; tetikleyici olmasa chk_varyant_ozellik_degerleri_tek_deger yakalar)

-- Deneme 14 (Yo-06): Hiçbir değer sütunu dolu olmayan özellik değeri ekleme
-- INSERT INTO Varyant_Ozellik_Degerleri (varyant_id, ozellik_id) VALUES ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN'));
-- Hata Mesajı: ERROR: Özellik 1 tipi METIN ama hiçbir değeri girildi
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (tetikleyici CHECK'ten önce çalışıyor; tetikleyici olmasa chk_varyant_ozellik_degerleri_tek_deger yakalar)

-- Deneme 15 (Tur4): Kök kategoriyi (MEDIKAL) kendi alt kategorisine (MED-SARF) bağlayarak döngü oluşturma
-- UPDATE Kategoriler SET ust_kategori_id = (SELECT kategori_id FROM Kategoriler WHERE kod = 'MED-SARF') WHERE kod = 'MEDIKAL';
-- Hata Mesajı: ERROR: Kategori döngüsü: MEDIKAL kategorisi kendi alt dalındaki bir kategoriye (kategori_id=3) bağlanamaz
-- Tetiklenen Kısıt: trg_kategori_dongu_engel (tetikleyici, üst zincirde kaydın kendisini bulunca RAISE EXCEPTION)

-- Deneme 16 (Tur4): fn_birim_cevir ile ürün için tanımlı olmayan birime (PALET) çevirme
-- SELECT fn_birim_cevir((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT birim_id FROM Birimler WHERE kod = 'PALET'), 1);
-- Hata Mesajı: ERROR: Ürün 1 için birim 3 dönüşümü tanımlı değil
-- Tetiklenen Kısıt: fn_birim_cevir (fonksiyon içindeki RAISE EXCEPTION, Urun_Birim_Donusumleri'nde satır yok)

-- Kontrol 1 (Tur4): fn_birim_cevir: 3 koli eldiven kaç adet? (1 koli = 1000 adet, beklenen 3000)
-- SELECT fn_birim_cevir((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT birim_id FROM Birimler WHERE kod = 'KOLI'), 3);
-- Sonuç: 3000.0000

-- Kontrol 2 (Tur4): fn_birim_cevir: birim zaten temel birim (ADET) ise miktar aynen döner (beklenen 7)
-- SELECT fn_birim_cevir((SELECT urun_id FROM Urunler WHERE urun_kodu = 'ELD-NTR-001'), (SELECT birim_id FROM Birimler WHERE kod = 'ADET'), 7);
-- Sonuç: 7

-- Kontrol 3 (Tur4): fn_gecerli_vergi_orani: KDV20 için 2023-01-01 tarihinde yürürlükteki oran (beklenen 18.00)
-- SELECT fn_gecerli_vergi_orani((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'), '2023-01-01');
-- Sonuç: 18.00

-- Kontrol 4 (Tur4): fn_gecerli_vergi_orani: KDV20 için 2026-12-14 tarihinde yürürlükteki oran, süresiz dönem (beklenen 20.00)
-- SELECT fn_gecerli_vergi_orani((SELECT vergi_id FROM Vergi_Tanimlari WHERE kod = 'KDV20'), '2026-12-14');
-- Sonuç: 20.00

-- Kontrol 5 (Tur4): Alt kategoriyi başka bir kökün altına taşımak döngü değildir, tetikleyici izin verir
-- UPDATE Kategoriler SET ust_kategori_id = (SELECT kategori_id FROM Kategoriler WHERE kod = 'MEDIKAL') WHERE kod = 'GIDA-ICECEK' RETURNING kod, ust_kategori_id;
-- Sonuç: ('GIDA-ICECEK', 1)

-- Deneme 17 (Tur4): Kimlikleri elle verilen iki kategoriyi tek INSERT ile karşılıklı üst yapma (A'nın üstü B, B'nin üstü A)
-- INSERT INTO Kategoriler (kategori_id, ust_kategori_id, kod, ad) VALUES (901, 902, 'DONGU-A', 'Döngü A'), (902, 901, 'DONGU-B', 'Döngü B');
-- Hata Mesajı: ERROR: Kategori döngüsü: DONGU-B kategorisi kendi alt dalındaki bir kategoriye (kategori_id=901) bağlanamaz
-- Tetiklenen Kısıt: trg_kategori_dongu_engel (tetikleyici; ikinci satır işlenirken zincirdeki ilk satırın ust_kategori_id değeri kaydın kendisi)

-- Deneme 18 (Yo-10): SAYI tipli özelliğe (OLCUM_UST_SINIR) metin değer yazma
-- UPDATE Varyant_Ozellik_Degerleri SET deger_sayi = NULL, deger_metin = 'kırk iki' WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD') AND ozellik_id = (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'OLCUM_UST_SINIR');
-- Hata Mesajı: ERROR: Özellik 3 tipi SAYI ama METIN değeri girildi
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (tetikleyici: dolu sütun özelliğin veri_tipi ile uyuşmuyor)

-- Deneme 19 (Yo-10): MED-SARF kategorisine tanımlı BEDEN özelliğini MED-CIHAZ ürününün varyantına (termometre) yazma
-- INSERT INTO Varyant_Ozellik_Degerleri (varyant_id, ozellik_id, deger_metin) VALUES ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'TRM-DIJ-01-STD'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN'), 'M');
-- Hata Mesajı: ERROR: Özellik 1 varyantın (varyant_id=4) ürün kategorisine tanımlı değil
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (tetikleyici: özellik, varyantın kategori zincirinde tanımlı değil)

-- Deneme 20 (Yo-10): Zorunlu özelliğin (BEDEN) değerini silme
-- DELETE FROM Varyant_Ozellik_Degerleri WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S') AND ozellik_id = (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN');
-- Hata Mesajı: ERROR: Zorunlu özelliğin (ozellik_id=1) değeri silinemez
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (tetikleyici BEFORE DELETE: zorunlu özellik değeri silinemez)

-- Kontrol 6 (Yo-10): Doğru tipte ve doğru kategoride değer ekleme kabul ediliyor (maske MED-SARF, BEDEN METIN)
-- INSERT INTO Varyant_Ozellik_Degerleri (varyant_id, ozellik_id, deger_metin) VALUES ((SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'MSK-CER-3K-MAVI'), (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN'), 'Tek Beden') RETURNING varyant_id, ozellik_id, deger_metin;
-- Sonuç: (3, 1, Tek Beden)

-- Kontrol 7 (Yo-10): Zorunlu olmayan özelliğin (STERIL_MI) değeri silinebiliyor
-- DELETE FROM Varyant_Ozellik_Degerleri WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S') AND ozellik_id = (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'STERIL_MI') RETURNING ozellik_id, deger_mantiksal;
-- Sonuç: (2, false)

-- Kontrol 8 (Yo-10): Liste fiyatı değişince tarihçeye eski ve yeni fiyat yazılıyor (oturum kullanıcısı ayarlı değil, degistiren_id boş)
-- UPDATE Urun_Varyantlari SET liste_fiyati = 15.25 WHERE sku = 'ELD-NTR-001-S';
-- SELECT eski_fiyat, yeni_fiyat, degistiren_id FROM Urun_Fiyat_Gecmisi WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S') ORDER BY gecmis_id DESC LIMIT 1;
-- Sonuç: (14.50, 15.25, NULL)

-- Kontrol 9 (Yo-10): app.kullanici_id ayarlıyken değiştiren kullanıcı da kaydediliyor
-- SELECT set_config('app.kullanici_id', (SELECT kullanici_id::text FROM Kullanicilar WHERE kullanici_adi = 'zekeriya.admin'), true);
-- UPDATE Urun_Varyantlari SET liste_fiyati = 15.00 WHERE sku = 'ELD-NTR-001-S';
-- SELECT eski_fiyat, yeni_fiyat, degistiren_id FROM Urun_Fiyat_Gecmisi WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S') ORDER BY gecmis_id DESC LIMIT 1;
-- Sonuç: (14.50, 15.00, 1)

-- Kontrol 10 (Yo-10): Fiyat aynı değerle güncellenince tarihçe satırı yazılmıyor (örnek verideki tek kayıt kalıyor)
-- UPDATE Urun_Varyantlari SET liste_fiyati = liste_fiyati WHERE sku = 'ELD-NTR-001-S';
-- SELECT count(*) FROM Urun_Fiyat_Gecmisi WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S');
-- Sonuç: 1

-- Deneme 21 (Yo-10): Negatif fiyatla güncelleme CHECK'e takılıyor; tetikleyici AFTER olduğu için hiç çalışmıyor, tarihçeye yanlış satır düşmüyor
-- UPDATE Urun_Varyantlari SET liste_fiyati = -1 WHERE sku = 'ELD-NTR-001-S';
-- Hata Mesajı: ERROR: new row for relation "urun_varyantlari" violates check constraint "chk_urun_varyantlari_fiyat"
-- Detay: Failing row contains (1, 1, 1, ELD-NTR-001-S, 08691234500110, S Beden, -1.00, t).
-- Tetiklenen Kısıt: chk_urun_varyantlari_fiyat (CHECK liste_fiyati >= 0 kısıtı)

-- Kontrol 11 (Yo-10): Deneme 24 sonrası tarihçe sayısı değişmedi
-- SELECT count(*) FROM Urun_Fiyat_Gecmisi WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-S');
-- Sonuç: 1

-- Deneme 22 (Yo-10): Zorunlu özelliğin değer satırını UPDATE ile başka özelliğe taşıma (silme yasağını dolanma denemesi)
-- UPDATE Varyant_Ozellik_Degerleri SET ozellik_id = (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'STERIL_MI'), deger_metin = NULL, deger_mantiksal = TRUE WHERE varyant_id = (SELECT varyant_id FROM Urun_Varyantlari WHERE sku = 'ELD-NTR-001-M') AND ozellik_id = (SELECT ozellik_id FROM Ozellik_Tanimlari WHERE kod = 'BEDEN');
-- Hata Mesajı: ERROR: Özellik değerinin varyantı veya özelliği değiştirilemez, satırı silip yeniden ekleyin
-- Tetiklenen Kısıt: trg_ozellik_deger_tip_kontrol (tetikleyici BEFORE UPDATE: varyant_id ve ozellik_id değiştirilemez)
