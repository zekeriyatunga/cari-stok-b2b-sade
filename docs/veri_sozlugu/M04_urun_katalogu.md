# M4 Ürün kataloğu  (M04)

**Sahibi:** Yoldas · **Tablo numaraları:** 20, 21, 22, 23, 24, 25, 26, 28, 32 · **Adet:** 9

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 20 · Kategoriler

*Amaç:* Sınırsız derinlikte kategori ağacı (öz-referans). Lot ve SKT zorunluluğu kategori bazında tanımlanır; döngü tetikleyiciyle engellenir.

- `kategori_id` SERIAL PK
- `ust_kategori_id` INT FK→Kategoriler
- `kod` VARCHAR(20) NOT NULL UQ
- `ad` VARCHAR(100) NOT NULL
- `lot_zorunlu_mu` BOOLEAN NOT NULL DEFAULT FALSE
- `skt_zorunlu_mu` BOOLEAN NOT NULL DEFAULT FALSE
- *Tablo kısıtı:* CHECK(ust_kategori_id <> kategori_id)

## 21 · Markalar

*Amaç:* Üretici marka tanımları.

- `marka_id` SERIAL PK
- `kod` VARCHAR(30) NOT NULL UQ
- `ad` VARCHAR(100) NOT NULL
- `mensei_ulke_id` SMALLINT FK→Ulkeler

## 22 · Birimler

*Amaç:* Adet, koli, palet, kg, litre, metre gibi ölçü birimleri (e-belgedeki UN/ECE kodu ile).

- `birim_id` SMALLSERIAL PK
- `kod` VARCHAR(10) NOT NULL UQ
- `ad` VARCHAR(40) NOT NULL
- `unece_kodu` VARCHAR(5)
- `kesirli_mi` BOOLEAN NOT NULL DEFAULT FALSE

## 23 · Vergi_Tanimlari

*Amaç:* KDV ve tevkifat türleri. Oranın kendisi tarihçeli olarak ayrı tabloda tutulur.

- `vergi_id` SMALLSERIAL PK
- `vergi_tipi` VARCHAR(10) NOT NULL CHECK IN('KDV','TEVKIFAT')
- `kod` VARCHAR(20) NOT NULL UQ
- `ad` VARCHAR(80) NOT NULL

## 24 · Vergi_Oran_Donemleri

*Amaç:* Vergi oranlarının yürürlük dönemleri; aynı vergi için çakışan dönem EXCLUDE kısıtıyla engellenir.

- `donem_id` SERIAL PK
- `vergi_id` SMALLINT FK→Vergi_Tanimlari NOT NULL
- `oran_yuzde` NUMERIC(5,2) NOT NULL CHECK(0..100)
- `baslangic` DATE NOT NULL
- `bitis` DATE
- *Tablo kısıtı:* CHECK(bitis IS NULL OR bitis >= baslangic)
- *Tablo kısıtı:* EXCLUDE USING gist (vergi_id WITH =, daterange(baslangic, bitis, '[]') WITH &&)

## 25 · Urunler

*Amaç:* Ürün kartı. Stok miktarları her zaman temel birimde tutulur.

- `urun_id` SERIAL PK
- `tanimlayan_isletme_id` INT FK→Isletmeler NOT NULL
- `kategori_id` INT FK→Kategoriler NOT NULL
- `marka_id` INT FK→Markalar
- `temel_birim_id` SMALLINT FK→Birimler NOT NULL
- `kdv_vergi_id` SMALLINT FK→Vergi_Tanimlari NOT NULL
- `urun_kodu` VARCHAR(40) NOT NULL
- `ad` VARCHAR(200) NOT NULL
- `gtip_kodu` VARCHAR(12)
- `urun_tipi` VARCHAR(12) NOT NULL CHECK IN('TICARI','HAMMADDE','YARI_MAMUL','MAMUL','SET')
- `aktif_mi` BOOLEAN NOT NULL DEFAULT TRUE
- *Tablo kısıtı:* UQ(tanimlayan_isletme_id, urun_kodu)

## 26 · Urun_Birim_Donusumleri

*Amaç:* 1 koli = 24 adet gibi dönüşümler; çarpan her zaman temel birime göredir, böylece zincirleme dönüşüm olmaz.

- `donusum_id` SERIAL PK
- `urun_id` INT FK→Urunler NOT NULL
- `birim_id` SMALLINT FK→Birimler NOT NULL
- `carpan` NUMERIC(12,4) NOT NULL CHECK(>0)
- `barkod` VARCHAR(20) UQ
- `agirlik_kg` NUMERIC(10,3)
- `hacim_desi` NUMERIC(10,3)
- *Tablo kısıtı:* UQ(urun_id, birim_id)

## 28 · Urun_Varyantlari

*Amaç:* Satılabilir/stoklanabilir en küçük birim (SKU). Renk, beden, ebat gibi ayırt edici bilgi varyant adında yazılır.

- `varyant_id` SERIAL PK
- `urun_id` INT FK→Urunler NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `sku` VARCHAR(50) NOT NULL UQ
- `gtin` VARCHAR(14) UQ
- `varyant_adi` VARCHAR(150) NOT NULL
- `liste_fiyati` NUMERIC(15,2) NOT NULL CHECK(>=0)
- `aktif_mi` BOOLEAN NOT NULL DEFAULT TRUE
- *Tablo kısıtı:* UQ(urun_id, varyant_adi)

## 32 · Urun_Fiyat_Gecmisi

*Amaç:* Liste fiyatı değişikliklerinin tarihçesi; tetikleyici tarafından yazılır.

- `gecmis_id` BIGSERIAL PK
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `eski_fiyat` NUMERIC(15,2) NOT NULL
- `yeni_fiyat` NUMERIC(15,2) NOT NULL
- `degistiren_id` INT FK→Kullanicilar
- `degisim_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
