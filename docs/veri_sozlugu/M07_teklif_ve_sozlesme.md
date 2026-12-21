# M7 Teklif  (M07)

**Sahibi:** Zekeriya · **Tablo numaraları:** 51, 52 · **Adet:** 2

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 51 · Teklifler

*Amaç:* Satıcının resmi fiyat teklifi; revizyonlu.

- `teklif_id` SERIAL PK
- `alici_isletme_id` INT FK→Isletmeler NOT NULL
- `satici_isletme_id` INT FK→Isletmeler NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `teklif_no` VARCHAR(30) NOT NULL
- `revizyon_no` SMALLINT NOT NULL DEFAULT 1
- `kur_degeri` NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK(>0)
- `gecerlilik_bitis` DATE NOT NULL
- `odeme_vadesi_gun` SMALLINT NOT NULL DEFAULT 0 CHECK(>=0)
- `genel_toplam` NUMERIC(15,2) NOT NULL DEFAULT 0  -- istisna (a)
- `durum` VARCHAR(10) NOT NULL CHECK IN('TASLAK','GONDERILDI','KABUL','RED','SIPARIS')
- *Tablo kısıtı:* UQ(teklif_no, revizyon_no)
- *Tablo kısıtı:* CHECK(alici_isletme_id <> satici_isletme_id)

## 52 · Teklif_Detaylari

*Amaç:* Teklif kalemleri. Fiyat ve KDV oranı teklif anındaki değer olarak saklanır.

- `teklif_detay_id` SERIAL PK
- `teklif_id` INT FK→Teklifler NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `birim_id` SMALLINT FK→Birimler NOT NULL
- `miktar` NUMERIC(14,3) NOT NULL CHECK(>0)
- `birim_fiyat` NUMERIC(15,2) NOT NULL CHECK(>=0)
- `iskonto_orani` NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK(0..100)
- `kdv_orani` NUMERIC(5,2) NOT NULL  -- anlık görüntü
- `teslim_suresi_gun` SMALLINT CHECK(>=0)
