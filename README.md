# Cari-Stok B2B Projesi (Sade — 13 Modül, 55 Tablo)

Bu repo, 96 tabloluk v5 tasarımının 55 tabloya sadeleştirilmiş kopyasıdır. Kaldırılan tabloların dosya numaraları boş bırakıldı; `db/01_tablolar/` ve veri sözlüğündeki numara boşlukları bu sadeleştirmeden gelir.

## 1. Geliştirme Ortamı Kurulumu (K-00)

### 1.1. Gereksinimler
- **PostgreSQL 15 veya üstü** (şema `UNIQUE NULLS NOT DISTINCT` ve `btree_gist` kullanır). Sürümü `python -m app.db_test` komutu yazdırır; 15'ten küçükse PostgreSQL'i yükseltin.
- **Python 3**, **Git**, **pgAdmin**.

### 1.2. Sanal Ortam (Virtual Environment)

#### Windows için:
```bash
python -m venv venv
# Windows PowerShell için:
.\venv\Scripts\Activate.ps1
# Komut İstemi (CMD) için (PowerShell izin hatası verirse):
venv\Scripts\activate
# Git Bash için:
source venv/Scripts/activate

pip install -r requirements.txt
```

#### Mac için kurulum (Yoldaş):
```bash
python3 -m venv venv
source venv/bin/activate
pip3 install -r requirements.txt
cp .env.example .env
```
> **Not (Mac / Postgres.app):** Postgres.app kullanıyorsan `.env` içinde `DB_USER` Mac kullanıcı adındır, `DB_PASSWORD` boş kalır.

### 1.3. Çevre Değişkenleri (`.env`)
Kök dizindeki `.env.example` dosyasını kopyalayıp `.env` adında yeni bir dosya oluşturun ve yerel PostgreSQL bilgilerinizi girin:
```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=cari_stok
DB_USER=postgres
DB_PASSWORD=kendi_yerel_sifreniz
SECRET_KEY=rastgele_uzun_bir_metin
```

### 1.4. Veritabanının Hazırlanması ve Tabloları Kurma
1. pgAdmin veya `psql` ile yerel makinenizde **UTF8** kodlamasıyla `cari_stok` adında boş bir veritabanı açın (pgAdmin'de *Definition* sekmesi → *Encoding: UTF8*):
   ```sql
   CREATE DATABASE cari_stok ENCODING 'UTF8';
   ```
2. Bağlantıyı ve PostgreSQL sürümünü (15+) doğrulamak için proje kök dizininde şu komutu çalıştırın:
   ```bash
   python -m app.db_test
   ```
   Ekranda `[BAŞARILI]` çıktısını ve sunucu sürümünü görmelisiniz.
3. Tabloları kurmak için repo kök klasöründeyken:
   ```bash
   psql -d cari_stok -f db/kur.sql
   ```
   - Windows'ta `psql` PATH'te değilse **"SQL Shell (psql)"** açın, sırayla `\cd C:/proje/yolu`, `\c cari_stok`, `\i db/kur.sql` yazın (yolda düz eğik çizgi `/` kullanın). Komut satırında `-U postgres` eklemeniz gerekebilir.
   - Baştan başlamak (şemayı sıfırlamak) için önce `db/sifirla.sql` dosyasını aynı şekilde çalıştırın.
   - `kur.sql` ilk hatada durur (`ON_ERROR_STOP`). Hata mesajının hangi dosyada çıktığına bakın.

### 1.5. Uygulamayı Çalıştırma
`db/kur.sql` ile tablolar, ardından `db/02_ornek_veri` altındaki M01, M02 ve M03 verileri yüklendikten sonra:
```bash
python run.py
```
Tarayıcıda `http://127.0.0.1:5000` adresi giriş sayfasını açar. Deneme kullanıcıları `db/02_ornek_veri/M03_rbac_veri.sql` dosyasındadır.

### 1.6. Sık Görülen Sorunlar
- Türkçe Windows'ta bağlantı hatası `UnicodeDecodeError ... 0xfd` gibi görünebilir. Bu genelde şifre yanlış, veritabanı adı yanlış ya da PostgreSQL servisi kapalı demektir. Önce `.env` dosyasına bakın.
- `extension "btree_gist" is not available` hatası PostgreSQL'in eksik kurulduğunu gösterir; kurulumu "contrib/ek paketler" dahil yenileyin.
- Bir tablo dosyası `"relation ... does not exist"` derse, o tablonun bağlı olduğu üst tablo henüz repoya gelmemiştir: `git pull origin main` yapın.

---

## 2. Veri Sözlüğü ve Proje Dokümanları

- **Modül Bazlı Veri Sözlüğü (`docs/veri_sozlugu/`):** 13 modül ve 55 tablonun tüm sütun, veri tipi ve kısıt tanımları `docs/veri_sozlugu/` altındaki Markdown dosyalarında yazılıdır. Tablo yazarken yalnızca kendi modülünüzün dosyasını açıp oradaki sütun listesine birebir uyun.
- **Resmi Proje Belgeleri (`docs/`):**
  - `docs/Veritabani_Proje_Analiz_Formu_Cari_Stok_v5.docx`
  - `docs/Ek_Veri_Sozlugu_ve_Uygulama_Plani_v5.docx`
- **Tur Görev Kartları ve Plan (`docs/tur_gorevleri/`):** Her turun kişisel görev kartları ve tur takvimi bu klasörde paylaşılır.

---

## 3. Git Kuralları ve İş Akışı

Kesin Kural: `main` dalına doğrudan tablo/kod push edilmez! Her görev ayrı dalda geliştirilir ve Pull Request (PR) üzerinden `main` dalına alınır.

### 3.1. Standart Geliştirme Döngüsü
1. Her çalışmaya başlamadan önce ana daldaki güncellemeleri çekin:
   ```bash
   git checkout main
   git pull origin main
   ```
2. Size atanan görev için yeni bir dal açın ve o dala geçin:
   ```bash
   git checkout -b kisi/gorev-kodu-aciklama
   ```
3. Yalnızca kendi görev kartınızdaki dosyaları düzenleyin (`db/01_tablolar/` içine sadece `CREATE TABLE` ve kısıtlar/indeksler; örnek veriler `db/02_ornek_veri/`, kısıt testleri `db/testler/` altına), `db/sifirla.sql` + `db/kur.sql` ile test edin ve sahneye alın:
   ```bash
   git add .
   ```
4. Görev kodunu belirten net bir commit mesajı yazın:
   ```bash
   git commit -m "GÖREV-KODU: Yapılan işin kısa özeti"
   ```
5. Dalınızı GitHub'a gönderin:
   ```bash
   git push -u origin kisi/gorev-kodu-aciklama
   ```
6. GitHub arayüzüne girerek `main` dalına doğru bir **Pull Request (PR)** oluşturun (önce Yoldaş, ardından Zekeriya inceler; Yoldaş'ın PR'larını Zekeriya inceler).

---

### 3.2. Ekip Üyeleri İçin Tur 2 Örnek Komut Akışları

#### 1. Emin (Kritik Yol — İlk Görev: `Em-02` Referans Tabloları 01, 03, 04, 05, 07)
```bash
git checkout main
git pull origin main
git checkout -b emin/Em-02-referans-1

# ... db/01_tablolar/ altındaki 01, 03, 04, 05, 07 dosyalarını yaz ve kur.sql ile test et ...

git add .
git commit -m "Em-02: M1 temel referans tablolari (01, 03, 04, 05, 07) tamamlandi"
git push -u origin emin/Em-02-referans-1
```

#### 2. Yoldaş (İlk Görev: `Yo-01` Birimler, Vergi_Tanimlari — 22, 23)
```bash
git checkout main
git pull origin main
git checkout -b yoldas/Yo-01-birim-vergi

# ... 22, 23 tablo dosyalarını, M04_katalog_veri.sql ve M04_katalog_testleri.sql dosyalarını yaz ...

git add .
git commit -m "Yo-01: Birimler ve Vergi_Tanimlari tamamlandi"
git push -u origin yoldas/Yo-01-birim-vergi
```

#### 3. Buğra (İlk Görev: `Bu-02` Hareket_Tipleri — 43)
```bash
git checkout main
git pull origin main
git checkout -b bugra/Bu-02-hareket-tipleri

# ... db/01_tablolar/43_hareket_tipleri.sql, M06_depo_veri.sql ve M06_depo_testleri.sql yaz ...

git add .
git commit -m "Bu-02: Hareket_Tipleri"
git push -u origin bugra/Bu-02-hareket-tipleri
```

#### 4. Zekeriya (Tur 2: `M2` İşletme/Şube/Adres 10, 12, 13 ve `M3` RBAC 15, 18, 19)
```bash
git checkout main
git pull origin main
git checkout -b zekeriya/Tur2-M02-M03

# ... M2 (10, 12, 13) ve M3 (15, 18, 19) tablolarını ve db/02_ornek_veri/M02_isletme_veri.sql dosyasını hazırla ...

git add .
git commit -m "Tur2: M2 ve M3 tablolari ve M02 ornek verisi eklendi"
git push -u origin zekeriya/Tur2-M02-M03
```
> **PR Kuralı:** `.github/workflows/kur.yml` otomatik kurulum denetimi yeşil olmadan hiçbir PR birleştirilmez.