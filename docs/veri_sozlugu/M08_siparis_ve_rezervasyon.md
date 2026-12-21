# M8 Sipariş ve rezervasyon  (M08)

**Sahibi:** Zekeriya · **Tablo numaraları:** 55, 56, 57, 58, 60 · **Adet:** 5

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 55 · Siparis_Durumlari

*Amaç:* TASLAK, ONAY_BEKLIYOR, ONAYLANDI, HAZIRLANIYOR, KISMI_SEVK, TAMAMLANDI, IPTAL.

- `durum_id` SMALLSERIAL PK
- `kod` VARCHAR(20) NOT NULL UQ
- `ad` VARCHAR(60) NOT NULL
- `sira_no` SMALLINT NOT NULL UQ
- `stok_rezerve_eder_mi` BOOLEAN NOT NULL DEFAULT FALSE
- `iptal_edilebilir_mi` BOOLEAN NOT NULL DEFAULT TRUE

## 56 · Siparisler

*Amaç:* Sipariş başlığı. Teslimat ve fatura adresinin alıcıya ait olduğu bileşik FK ile garanti edilir.

- `siparis_id` SERIAL PK
- `siparis_no` VARCHAR(30) NOT NULL UQ
- `alici_isletme_id` INT FK→Isletmeler NOT NULL
- `satici_isletme_id` INT FK→Isletmeler NOT NULL
- `teklif_id` INT FK→Teklifler
- `teslimat_adres_id` INT NOT NULL
- `fatura_adres_id` INT NOT NULL
- `durum_id` SMALLINT FK→Siparis_Durumlari NOT NULL
- `para_birimi_id` SMALLINT FK→Para_Birimleri NOT NULL
- `kur_degeri` NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK(>0)
- `siparis_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
- `genel_toplam` NUMERIC(15,2) NOT NULL DEFAULT 0  -- istisna (a)
- `olusturan_id` INT FK→Kullanicilar NOT NULL
- *Tablo kısıtı:* CHECK(alici_isletme_id <> satici_isletme_id)
- *Tablo kısıtı:* FK(teslimat_adres_id, alici_isletme_id) -> Adresler(adres_id, isletme_id)
- *Tablo kısıtı:* FK(fatura_adres_id, alici_isletme_id) -> Adresler(adres_id, isletme_id)

## 57 · Siparis_Detaylari

*Amaç:* Sipariş kalemleri; fiyat sipariş anında sabitlenir. Sevk edilen ve kalan miktar irsaliyelerden görünümle hesaplanır.

- `siparis_detay_id` SERIAL PK
- `siparis_id` INT FK→Siparisler NOT NULL
- `varyant_id` INT FK→Urun_Varyantlari NOT NULL
- `birim_id` SMALLINT FK→Birimler NOT NULL
- `miktar` NUMERIC(14,3) NOT NULL CHECK(>0)
- `birim_fiyat` NUMERIC(15,2) NOT NULL CHECK(>=0)  -- anlık görüntü
- `iskonto_orani` NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK(0..100)
- `kdv_orani` NUMERIC(5,2) NOT NULL  -- anlık görüntü
- `mal_fazlasi_mi` BOOLEAN NOT NULL DEFAULT FALSE
- *Tablo kısıtı:* UQ(siparis_detay_id, varyant_id)  -- bileşik FK hedefi

## 58 · Siparis_Durum_Tarihcesi

*Amaç:* Sipariş durum geçişlerinin değiştirilemez günlüğü.

- `tarihce_id` BIGSERIAL PK
- `siparis_id` INT FK→Siparisler NOT NULL
- `eski_durum_id` SMALLINT FK→Siparis_Durumlari
- `yeni_durum_id` SMALLINT FK→Siparis_Durumlari NOT NULL
- `kullanici_id` INT FK→Kullanicilar NOT NULL
- `degisim_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()

## 60 · Stok_Rezervasyonlari

*Amaç:* Hangi sipariş kaleminin hangi raf/lot stoğunu ayırdığı. Sevkte doğru satırın rezervi bu kayıt üzerinden serbest bırakılır.

- `rezervasyon_id` BIGSERIAL PK
- `siparis_detay_id` INT FK→Siparis_Detaylari NOT NULL
- `lokasyon_id` INT FK→Depo_Lokasyonlari NOT NULL
- `lot_id` INT FK→Parti_Lotlar
- `miktar` NUMERIC(14,3) NOT NULL CHECK(>0)  -- temel birim
- `durum` VARCHAR(10) NOT NULL DEFAULT 'AKTIF' CHECK IN('AKTIF','SEVK','IPTAL')
- `olusturma_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
