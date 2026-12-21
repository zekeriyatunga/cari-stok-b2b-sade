# M1 Referans veriler  (M01)

**Sahibi:** Emin · **Tablo numaraları:** 01, 02, 03, 04, 05, 06, 07 · **Adet:** 7

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 01 · Para_Birimleri

*Amaç:* TRY, USD, EUR gibi para birimleri. Tüm tutar taşıyan tablolar buraya bağlanır.

- `para_birimi_id` SMALLSERIAL PK
- `kod_iso` CHAR(3) NOT NULL UQ
- `ad` VARCHAR(40) NOT NULL
- `sembol` VARCHAR(5) NOT NULL

## 02 · Doviz_Kurlari

*Amaç:* Günlük TCMB kurları (TRY karşılığı). Dövizli belgede kur önerisi ve kur farkı hesabı için kullanılır.

- `kur_id` SERIAL PK
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `kur_tarihi` DATE NOT NULL
- `alis` NUMERIC(12,4) NOT NULL CHECK(>0)
- `satis` NUMERIC(12,4) NOT NULL CHECK(>=alis)
- *Tablo kısıtı:* UQ(para_birimi_id, kur_tarihi)

## 03 · Ulkeler

*Amaç:* Ülke referansı; marka menşei ve adres hiyerarşisinin kökü.

- `ulke_id` SMALLSERIAL PK
- `iso_kodu` CHAR(2) NOT NULL UQ
- `ad` VARCHAR(80) NOT NULL
- `varsayilan_pb_id` SMALLINT FK→Para_Birimleri

## 04 · Iller

*Amaç:* İl tanımları; adreslerde il adı tekrar edilmez.

- `il_id` SERIAL PK
- `ulke_id` SMALLINT FK→Ulkeler NOT NULL
- `plaka_kodu` VARCHAR(5)
- `ad` VARCHAR(80) NOT NULL
- *Tablo kısıtı:* UQ(ulke_id, ad)

## 05 · Ilceler

*Amaç:* İlçe tanımları; adres ve sevkiyat bölgesi analizinin en alt coğrafi birimi.

- `ilce_id` SERIAL PK
- `il_id` INT FK→Iller NOT NULL
- `ad` VARCHAR(80) NOT NULL
- *Tablo kısıtı:* UQ(il_id, ad)

## 06 · Bankalar

*Amaç:* Banka referansı; banka hesapları ve çekler banka adını metin olarak tekrar etmez.

- `banka_id` SMALLSERIAL PK
- `eft_kodu` VARCHAR(5) NOT NULL UQ
- `ad` VARCHAR(100) NOT NULL

## 07 · Vergi_Daireleri

*Amaç:* Vergi daireleri; işletme kartında daire adı ve ili tekrar edilmez.

- `vergi_dairesi_id` SERIAL PK
- `il_id` INT FK→Iller NOT NULL
- `daire_kodu` VARCHAR(10) NOT NULL UQ
- `ad` VARCHAR(100) NOT NULL
