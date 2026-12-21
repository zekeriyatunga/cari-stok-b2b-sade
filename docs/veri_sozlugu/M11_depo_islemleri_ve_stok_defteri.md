# M11 Depo işlemleri ve stok defteri  (M11)

**Sahibi:** Yoldas · **Tablo numaraları:** 74, 75, 76, 77, 78 · **Adet:** 5

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 74 · Depo_Transferleri

*Amaç:* Aynı işletmenin depoları arasındaki transfer fişi.

- `transfer_id` SERIAL PK
- `transfer_no` VARCHAR(30) NOT NULL UQ
- `kaynak_depo_id` INT FK→Depolar NOT NULL
- `hedef_depo_id` INT FK→Depolar NOT NULL
- `talep_eden_id` INT FK→Kullanicilar NOT NULL
- `onaylayan_id` INT FK→Kullanicilar
- `durum` VARCHAR(10) NOT NULL CHECK IN('TALEP','ONAY','YOLDA','TAMAM','IPTAL')
- `talep_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
- *Tablo kısıtı:* CHECK(kaynak_depo_id <> hedef_depo_id)

## 75 · Transfer_Detaylari

*Amaç:* Transfer kalemleri. Fire, gönderilen ile teslim alınan arasındaki farktır (sütun olarak tutulmaz).

- `transfer_detay_id` SERIAL PK
- `transfer_id` INT FK→Depo_Transferleri NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `lot_id` INT FK→Parti_Lotlar
- `kaynak_lokasyon_id` INT FK→Depo_Lokasyonlari NOT NULL
- `hedef_lokasyon_id` INT FK→Depo_Lokasyonlari
- `gonderilen_miktar` NUMERIC(14,3) NOT NULL CHECK(>0)
- `teslim_alinan_miktar` NUMERIC(14,3) CHECK(>=0 AND <= gonderilen_miktar)
- *Tablo kısıtı:* FK(lot_id, varyant_id) -> Parti_Lotlar(lot_id, varyant_id)  -- lot doğru ürüne ait

## 76 · Stok_Sayimlari

*Amaç:* Envanter sayımı. Açılış stoğu da bir sayım (ACILIS) olarak girilir.

- `sayim_id` SERIAL PK
- `sayim_no` VARCHAR(30) NOT NULL UQ
- `depo_id` INT FK→Depolar NOT NULL
- `sayim_tipi` VARCHAR(10) NOT NULL CHECK IN('ACILIS','GENEL','ROTASYON','SPOT')
- `sorumlu_id` INT FK→Kullanicilar NOT NULL
- `baslangic` TIMESTAMPTZ NOT NULL
- `durum` VARCHAR(10) NOT NULL CHECK IN('ACIK','ONAYLANDI','IPTAL')

## 77 · Stok_Sayim_Detaylari

*Amaç:* Sayım satırları; onayda fark kadar SAYIM_FAZLA/EKSIK hareketi üretilir.

- `sayim_detay_id` SERIAL PK
- `sayim_id` INT FK→Stok_Sayimlari NOT NULL
- `lokasyon_id` INT FK→Depo_Lokasyonlari NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `lot_id` INT FK→Parti_Lotlar
- `sistem_miktari` NUMERIC(14,3) NOT NULL  -- sayım anı
- `sayilan_miktar` NUMERIC(14,3) NOT NULL CHECK(>=0)
- `fark` NUMERIC(14,3) GENERATED (sayilan_miktar - sistem_miktari) STORED
- *Tablo kısıtı:* UNIQUE NULLS NOT DISTINCT (sayim_id, lokasyon_id, varyant_id, lot_id)
- *Tablo kısıtı:* FK(lot_id, varyant_id) -> Parti_Lotlar(lot_id, varyant_id)  -- lot doğru ürüne ait

## 78 · Stok_Hareketleri

*Amaç:* Değiştirilemez stok defteri. Her hareketin kaynak belgesi gerçek bir FK ile gösterilir (tam olarak biri dolu). Düzeltme ters kayıtla yapılır.

- `hareket_id` BIGSERIAL PK
- `hareket_tipi_id` SMALLINT FK→Hareket_Tipleri NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `lokasyon_id` INT FK→Depo_Lokasyonlari NOT NULL
- `lot_id` INT FK→Parti_Lotlar
- `miktar` NUMERIC(14,3) NOT NULL CHECK(>0)  -- temel birim
- `birim_maliyet` NUMERIC(15,4) CHECK(>=0)
- `irsaliye_detay_id` INT FK→Irsaliye_Detaylari
- `transfer_detay_id` INT FK→Transfer_Detaylari
- `sayim_detay_id` INT FK→Stok_Sayim_Detaylari
- `kullanici_id` INT FK→Kullanicilar NOT NULL
- `islem_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
- *Tablo kısıtı:* CHECK(num_nonnulls(irsaliye_detay_id, transfer_detay_id, sayim_detay_id) = 1)
- *Tablo kısıtı:* FK(lot_id, varyant_id) -> Parti_Lotlar(lot_id, varyant_id)  -- lot doğru ürüne ait
