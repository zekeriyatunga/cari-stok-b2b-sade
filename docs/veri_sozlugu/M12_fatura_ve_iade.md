# M12 Fatura  (M12)

**Sahibi:** Emin · **Tablo numaraları:** 79, 80 · **Adet:** 2

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 79 · Faturalar

*Amaç:* Resmi fatura. Taslak olarak oluşur, kalemler eklendikten sonra ONAYLANDI durumuna geçince cari kayıt tek seferde açılır.

- `fatura_id` SERIAL PK
- `fatura_no` VARCHAR(30) NOT NULL UQ
- `ettn` UUID UQ
- `fatura_tipi` VARCHAR(12) NOT NULL CHECK IN('SATIS','IADE','FIYAT_FARKI','KUR_FARKI')
- `senaryo` VARCHAR(10) NOT NULL CHECK IN('TEMEL','TICARI','E_ARSIV','IHRACAT')
- `duzenleyen_isletme_id` INT FK→Isletmeler NOT NULL
- `alici_isletme_id` INT FK→Isletmeler NOT NULL
- `fatura_adres_id` INT NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `kur_degeri` NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK(>0)
- `kesim_tarihi` DATE NOT NULL
- `vade_tarihi` DATE NOT NULL
- `genel_toplam` NUMERIC(15,2) NOT NULL DEFAULT 0  -- istisna (a)
- `durum` VARCHAR(10) NOT NULL DEFAULT 'TASLAK' CHECK IN('TASLAK','ONAYLANDI','IPTAL')
- *Tablo kısıtı:* CHECK(vade_tarihi >= kesim_tarihi)
- *Tablo kısıtı:* CHECK(duzenleyen_isletme_id <> alici_isletme_id)
- *Tablo kısıtı:* FK(fatura_adres_id, alici_isletme_id) -> Adresler(adres_id, isletme_id)

## 80 · Fatura_Detaylari

*Amaç:* Mal satırı irsaliye kalemine bağlanır (ürün ve birim oradan gelir); fiyat farkı / hizmet satırı açıklamalıdır. Birden çok irsaliye tek faturada birleşebilir.

- `fatura_detay_id` SERIAL PK
- `fatura_id` INT FK→Faturalar NOT NULL
- `irsaliye_detay_id` INT FK→Irsaliye_Detaylari
- `aciklama` VARCHAR(200)
- `miktar` NUMERIC(14,3) NOT NULL CHECK(>0)
- `birim_fiyat` NUMERIC(15,2) NOT NULL CHECK(>=0)
- `iskonto_orani` NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK(0..100)
- `kdv_orani` NUMERIC(5,2) NOT NULL
- `tevkifat_orani` NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK(0..100)
- *Tablo kısıtı:* CHECK(num_nonnulls(irsaliye_detay_id, aciklama) = 1)
