# M3 Kullanıcı ve yetki (RBAC)  (M03)

**Sahibi:** Zekeriya · **Tablo numaraları:** 15, 18, 19 · **Adet:** 3

Sütun satırı okuma: `PK` birincil anahtar, `FK→Tablo` yabancı anahtar, `UQ` benzersiz, `NOT NULL` boş olamaz, `CHECK(...)` koşul, `DEFAULT` varsayılan değer. İtalik satırlar tablo düzeyi kısıtlardır (ör. `UQ(a, b)`, bileşik FK, kısmi unique index).

## 15 · Roller

*Amaç:* Süper Admin, Firma Yöneticisi, Satın Alma, Satış, Depo, Kalite, Lojistik, Muhasebe rolleri.

- `rol_id` SMALLSERIAL PK
- `kod` VARCHAR(30) NOT NULL UQ
- `ad` VARCHAR(60) NOT NULL

## 18 · Kullanicilar

*Amaç:* Sisteme giriş yapan hesaplar; her kullanıcı bir işletmeye bağlıdır (satır düzeyi güvenliğin anahtarı).

- `kullanici_id` SERIAL PK
- `isletme_id` INT FK→Isletmeler NOT NULL
- `kullanici_adi` VARCHAR(50) NOT NULL UQ
- `email` VARCHAR(120) NOT NULL UQ
- `sifre_hash` VARCHAR(255) NOT NULL
- `ad` VARCHAR(60) NOT NULL
- `soyad` VARCHAR(60) NOT NULL
- `aktif_mi` BOOLEAN NOT NULL DEFAULT TRUE
- `son_giris` TIMESTAMPTZ

## 19 · Kullanici_Rolleri

*Amaç:* Kullanıcılar ile Roller arasındaki N:M ilişkinin ara tablosu.

- `kullanici_id` INT PK FK→Kullanicilar
- `rol_id` SMALLINT PK FK→Roller
- `atayan_id` INT FK→Kullanicilar
- `atanma_tarihi` TIMESTAMPTZ NOT NULL DEFAULT now()
