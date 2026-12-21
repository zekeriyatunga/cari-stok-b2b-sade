# M13 Finans ve cari  (M13)

**Sahibi:** Emin · **Tablo numaraları:** 84, 85, 86, 87, 88, 90, 92, 93 · **Adet:** 8

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 84 · Odeme_Yontemleri

*Amaç:* Havale/EFT, nakit, kredi kartı, DBS, çek, senet, mahsup.

- `yontem_id` SMALLSERIAL PK
- `kod` VARCHAR(20) NOT NULL UQ
- `ad` VARCHAR(60) NOT NULL
- `cek_senet_gerektirir_mi` BOOLEAN NOT NULL DEFAULT FALSE
- `valor_gun` SMALLINT NOT NULL DEFAULT 0 CHECK(>=0)

## 85 · Banka_Hesaplari

*Amaç:* İşletmelerin banka hesapları; bakiye görünümle hesaplanır.

- `banka_hesap_id` SERIAL PK
- `isletme_id` INT FK→Isletmeler NOT NULL
- `banka_id` SMALLINT FK→Bankalar NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `iban` VARCHAR(34) NOT NULL UQ CHECK(~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$')
- `hesap_tipi` VARCHAR(8) NOT NULL CHECK IN('VADESIZ','VADELI','DBS','POS')
- *Tablo kısıtı:* UQ(banka_hesap_id, isletme_id)  -- bileşik FK hedefi (Odemeler)

## 86 · Kasalar

*Amaç:* Şube nakit kasaları; işletmesi şube üzerinden bulunur. Ödemede kullanılan kasanın ödeme tarafına ait olduğunu trg_odeme_kontrol denetler.

- `kasa_id` SERIAL PK
- `sube_id` INT FK→Isletme_Subeleri NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `kod` VARCHAR(20) NOT NULL UQ
- `ad` VARCHAR(80) NOT NULL
- `sorumlu_id` INT FK→Kullanicilar

## 87 · Cek_Senetler

*Amaç:* Çek ve senet kartı. Evrakı elinde tutan alacaklı işletme ve evrakın durumu kartta tutulur (ciro zinciri izlenmez).

- `cek_senet_id` SERIAL PK
- `evrak_tipi` VARCHAR(5) NOT NULL CHECK IN('CEK','SENET')
- `portfoy_no` VARCHAR(30) NOT NULL UQ
- `seri_no` VARCHAR(40) NOT NULL
- `banka_id` SMALLINT FK→Bankalar
- `kesideci_isletme_id` INT FK→Isletmeler NOT NULL
- `alacakli_isletme_id` INT FK→Isletmeler NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `tutar` NUMERIC(15,2) NOT NULL CHECK(>0)
- `duzenleme_tarihi` DATE NOT NULL
- `vade_tarihi` DATE NOT NULL
- `durum` VARCHAR(12) NOT NULL DEFAULT 'PORTFOYDE' CHECK IN('PORTFOYDE','TAHSILDE','ODENDI','KARSILIKSIZ','IADE')
- *Tablo kısıtı:* CHECK(vade_tarihi >= duzenleme_tarihi)
- *Tablo kısıtı:* CHECK(evrak_tipi <> 'CEK' OR banka_id IS NOT NULL)
- *Tablo kısıtı:* CHECK(alacakli_isletme_id <> kesideci_isletme_id)

## 88 · Odemeler

*Amaç:* İki firma arasındaki tahsilat/ödeme belgesi. Paranın çıktığı ve girdiği kasa/banka hesabı ile çek/senetli ödemenin evrakı bu satırda tutulur; yöntem, kasa sahibi ve para birimi uyumunu trg_odeme_kontrol denetler.

- `odeme_id` SERIAL PK
- `odeme_no` VARCHAR(30) NOT NULL UQ
- `odeyen_isletme_id` INT FK→Isletmeler NOT NULL
- `alan_isletme_id` INT FK→Isletmeler NOT NULL
- `yontem_id` SMALLINT FK→Odeme_Yontemleri NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `kur_degeri` NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK(>0)
- `tutar` NUMERIC(15,2) NOT NULL CHECK(>0)
- `odeme_tarihi` DATE NOT NULL
- `dekont_no` VARCHAR(50)
- `cek_senet_id` INT FK→Cek_Senetler UQ
- `odeyen_kasa_id` INT FK→Kasalar
- `odeyen_banka_hesap_id` INT
- `alan_kasa_id` INT FK→Kasalar
- `alan_banka_hesap_id` INT
- `durum` VARCHAR(10) NOT NULL DEFAULT 'ONAYLANDI' CHECK IN('ONAYLANDI','IPTAL')
- *Tablo kısıtı:* CHECK(odeyen_isletme_id <> alan_isletme_id)
- *Tablo kısıtı:* CHECK(num_nonnulls(odeyen_kasa_id, odeyen_banka_hesap_id) <= 1)
- *Tablo kısıtı:* CHECK(num_nonnulls(alan_kasa_id, alan_banka_hesap_id) <= 1)
- *Tablo kısıtı:* FK(odeyen_banka_hesap_id, odeyen_isletme_id) -> Banka_Hesaplari(banka_hesap_id, isletme_id)
- *Tablo kısıtı:* FK(alan_banka_hesap_id, alan_isletme_id) -> Banka_Hesaplari(banka_hesap_id, isletme_id)

## 90 · Odeme_Kapatmalari

*Amaç:* Bir ödemenin hangi faturaları ne kadar kapattığı (N:M). Kapatma toplamı ödemeyi ve fatura kalanını aşamaz.

- `odeme_id` INT PK FK→Odemeler
- `fatura_id` INT PK FK→Faturalar
- `tutar` NUMERIC(15,2) NOT NULL CHECK(>0)

## 92 · Cari_Hareketler

*Amaç:* Değiştirilemez cari defter. Satıcı (alacaklı) – alıcı (borçlu) çifti için borç veya alacak. UNIQUE kısıtları sayesinde bir belge cariye en fazla bir kez yazılır ve iptalde en fazla bir kez ters kayıtla geri alınır.

- `cari_hareket_id` BIGSERIAL PK
- `alacakli_isletme_id` INT FK→Isletmeler NOT NULL
- `borclu_isletme_id` INT FK→Isletmeler NOT NULL
- `fatura_id` INT FK→Faturalar
- `odeme_id` INT FK→Odemeler
- `ters_kayit_mi` BOOLEAN NOT NULL DEFAULT FALSE
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `borc_tutari` NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK(>=0)
- `alacak_tutari` NUMERIC(15,2) NOT NULL DEFAULT 0 CHECK(>=0)
- `kur_degeri` NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK(>0)
- `vade_tarihi` DATE
- `islem_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
- *Tablo kısıtı:* CHECK(alacakli_isletme_id <> borclu_isletme_id)
- *Tablo kısıtı:* CHECK((borc_tutari > 0) <> (alacak_tutari > 0))
- *Tablo kısıtı:* CHECK(num_nonnulls(fatura_id, odeme_id) <= 1)  -- ikisi de boşsa açılış devri
- *Tablo kısıtı:* UQ(fatura_id, ters_kayit_mi)
- *Tablo kısıtı:* UQ(odeme_id, ters_kayit_mi)

## 93 · Cari_Risk_Limitleri

*Amaç:* Satıcının alıcıya tanıdığı kredi limiti; güncel risk görünümle hesaplanır, aşımda sipariş onayı engellenir.

- `risk_id` SERIAL PK
- `alacakli_isletme_id` INT FK→Isletmeler NOT NULL
- `borclu_isletme_id` INT FK→Isletmeler NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `acik_hesap_limiti` NUMERIC(16,2) NOT NULL DEFAULT 0 CHECK(>=0)
- `cek_senet_limiti` NUMERIC(16,2) NOT NULL DEFAULT 0 CHECK(>=0)
- `toplam_limit` NUMERIC(16,2) GENERATED (acik_hesap_limiti + cek_senet_limiti) STORED
- `siparis_engelle_mi` BOOLEAN NOT NULL DEFAULT TRUE
- *Tablo kısıtı:* UQ(alacakli_isletme_id, borclu_isletme_id)
- *Tablo kısıtı:* CHECK(alacakli_isletme_id <> borclu_isletme_id)
