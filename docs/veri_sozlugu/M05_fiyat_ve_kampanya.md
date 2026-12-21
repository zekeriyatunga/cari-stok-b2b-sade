# M5 Fiyat  (M05)

**Sahibi:** Yoldas · **Tablo numaraları:** 36 · **Adet:** 1

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 36 · Musteri_Ozel_Fiyatlar

*Amaç:* Belirli bir alıcıya tanımlı net fiyat. Aynı alıcı-ürün için çakışan dönemde iki fiyat tanımlanamaz.

- `ozel_fiyat_id` SERIAL PK
- `satici_isletme_id` INT FK→Isletmeler NOT NULL
- `alici_isletme_id` INT FK→Isletmeler NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `birim_id` SMALLINT FK→Birimler NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `ozel_fiyat` NUMERIC(15,2) NOT NULL CHECK(>0)
- `baslangic` DATE NOT NULL
- `bitis` DATE
- *Tablo kısıtı:* CHECK(satici_isletme_id <> alici_isletme_id)
- *Tablo kısıtı:* EXCLUDE USING gist (satici_isletme_id WITH =, alici_isletme_id WITH =, varyant_id WITH =, birim_id WITH =, daterange(baslangic, bitis, '[]') WITH &&)
