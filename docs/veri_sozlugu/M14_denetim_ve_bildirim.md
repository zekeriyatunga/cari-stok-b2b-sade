# M14 Denetim  (M14)

**Sahibi:** Bugra · **Tablo numaraları:** 95 · **Adet:** 1

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 95 · Sistem_Loglari

*Amaç:* Kritik tablolardaki değişikliklerin önceki/sonraki hali (JSONB, polimorfik referans – bilinçli istisna).

- `log_id` BIGSERIAL PK
- `kullanici_id` INT FK→Kullanicilar
- `tablo_adi` VARCHAR(60) NOT NULL
- `kayit_id` BIGINT NOT NULL
- `islem` VARCHAR(6) NOT NULL CHECK IN('INSERT','UPDATE','DELETE')
- `eski_veri` JSONB
- `yeni_veri` JSONB
- `islem_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
