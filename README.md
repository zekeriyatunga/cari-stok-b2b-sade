# Cari-Stok B2B Projesi (Sade — 13 Modül, 55 Tablo)

Bu repo, 96 tabloluk v5 tasarımının 55 tabloya sadeleştirilmiş kopyasıdır. Kaldırılan tabloların dosya numaraları boş bırakıldı; `db/01_tablolar/` ve veri sözlüğündeki numara boşlukları bu sadeleştirmeden gelir.

## 1. Geliştirme Ortamı Kurulumu (K-00)

Aşağıdaki adımlar Tur 6'da (Zk-11) sıfır bir klasöre `git clone` yapılarak Windows 11 + PowerShell'de baştan sona denendi. Komutlar repo kök klasöründe çalıştırılır.

### 1.1. Gereksinimler
- **PostgreSQL 15 veya üstü** (şema `UNIQUE NULLS NOT DISTINCT` ve `btree_gist` kullanır). Kurulumda "contrib / ek paketler" seçili kalmalı.
- **Python 3.10+**, **Git**; isteğe bağlı **pgAdmin**.
- `psql` PATH'te değilse PowerShell'de o oturum için ekleyin (sürüm numarasını kendi kurulumunuza göre değiştirin):
  ```powershell
  $env:PATH = "C:\Program Files\PostgreSQL\15\bin;" + $env:PATH
  psql --version
  ```

### 1.2. Projeyi indirme ve sanal ortam
```powershell
git clone https://github.com/zekeriyatunga/cari-stok-b2b-sade.git
cd cari-stok-b2b-sade
python -m venv venv
.\venv\Scripts\Activate.ps1        # CMD: venv\Scripts\activate   Git Bash: source venv/Scripts/activate
pip install -r requirements.txt
Copy-Item .env.example .env        # CMD: copy .env.example .env
```
> PowerShell `Activate.ps1` için "running scripts is disabled" derse: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` ya da CMD satırını kullanın.

#### Mac için (Yoldaş):
```bash
python3 -m venv venv
source venv/bin/activate
pip3 install -r requirements.txt
cp .env.example .env
```
> **Not (Mac / Postgres.app):** Aşağıdaki `psql -U postgres` komutlarında `-U postgres` yerine Mac kullanıcı adınızı yazın (ya da hiç yazmayın).

### 1.3. Veritabanını kurma
1. **UTF8** kodlamalı boş veritabanı:
   ```powershell
   psql -U postgres -c "CREATE DATABASE cari_stok ENCODING 'UTF8'"
   ```
2. Şema (55 tablo, tetikleyiciler, görünümler, yetkiler). `kur.sql` ilk hatada durur (`ON_ERROR_STOP`); hata mesajı hangi dosyada çıktığını yazar:
   ```powershell
   psql -U postgres -d cari_stok -f db/kur.sql
   ```
   "does not exist, skipping" ile biten NOTICE satırları normaldir.
3. Örnek veriler (13 dosya, modül sırasıyla; tek komut):
   ```powershell
   psql -U postgres -d cari_stok -f db/ornek_veri_yukle.sql
   ```
   `M13_finans_veri.sql` dosyasının sonunda `REFRESH MATERIALIZED VIEW mv_satis_karlilik;` çalışır; kârlılık raporu ancak bundan sonra dolu gelir. Fatura verisi sonradan değişirse aynı komut elle çalıştırılır.
   Dosyaları tek tek çalıştıracaksanız sıra `db/ornek_veri_yukle.sql` içindeki gibi olmalı ve her birine `-v ON_ERROR_STOP=1` eklenmeli; yoksa bir hata ekrandan kayar ve sonraki dosyalar eksik veriyle yüklenir.
4. Uygulamanın giriş rolü. Flask süper kullanıcıyla değil, `kur.sql`'in açtığı `cari_app` grubuna üye bir rolle bağlanır. Şifreyi kendiniz seçin ve aynısını `.env` dosyasındaki `DB_PASSWORD` satırına yazın (rol kümeye aittir; makinede bir kez açılır, `sifirla.sql` silmez):
   ```powershell
   psql -U postgres -c "CREATE ROLE cari_web LOGIN PASSWORD 'kendi_sifren' IN ROLE cari_app"
   ```
- **Baştan kurmak:** `psql -U postgres -d cari_stok -f db/sifirla.sql` şemayı tamamen siler; ardından 2. ve 3. adımlar tekrarlanır. `kur.sql` boş veritabanı ister, dolu şemaya ikinci kez çalıştırılırsa "already exists" hatasıyla durur.
- **pgAdmin / SQL Shell ile:** "SQL Shell (psql)" açıp `\cd C:/proje/yolu` (düz eğik çizgi), `\c cari_stok`, `\i db/kur.sql`, `\i db/ornek_veri_yukle.sql` yazın.
- **Yedekten kurmak (alternatif):** `db/yedek/cari_stok_ornek_veri.sql` örnek veriyle dolu hazır yedektir. Boş bir UTF8 veritabanına:
  ```powershell
  psql -U postgres -d cari_stok -v ON_ERROR_STOP=1 -f db/yedek/cari_stok_ornek_veri.sql
  psql -U postgres -d cari_stok -f db/05_yetkiler/yetkiler.sql
  ```
  Yedek şemanın o anki hâlidir; şema veya örnek veri değişince asıl kaynak `db/kur.sql` ve `db/02_ornek_veri/`'dir.

### 1.4. Çevre değişkenleri (`.env`)
`.env.example`'dan kopyaladığınız `.env` dosyasını düzenleyin:
```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=cari_stok
DB_USER=cari_web
DB_PASSWORD=kendi_sifren          # 1.3'te CREATE ROLE ile verdiğiniz şifre
SECRET_KEY=rastgele_uzun_bir_metin
```
Bağlantıyı ve sunucu sürümünü doğrulayın; `[BAŞARILI]` ve `PostgreSQL 15` veya üstü görmelisiniz:
```powershell
python -m app.db_test
```

### 1.5. Uygulamayı çalıştırma
```powershell
python run.py
```
Tarayıcıda `http://127.0.0.1:5000` giriş sayfasını açar. Deneme kullanıcıları ve şifreleri `db/02_ornek_veri/M03_rbac_veri.sql` dosyasındadır (yalnızca geliştirme ortamı içindir). Giriş sonrası ekranlar: Siparişler (liste, yeni, detay), Stok giriş/çıkış ve bakiye, Ürünler (liste, yeni).

### 1.6. Uçtan uca demo
Örnek veri yüklendikten sonra tekliften ödeme kapatmaya kadar bütün akış ve "kural reddediyor" anları:
```powershell
psql -U postgres -d cari_stok -f db/testler/E2E_demo.sql
```
Betik sonda ROLLBACK yapar; veritabanını değiştirmez, tekrar çalıştırılabilir.

### 1.7. Sık görülen sorunlar
- Türkçe Windows'ta bağlantı hatası `UnicodeDecodeError ... 0xfd` gibi görünebilir. Bu genelde şifre yanlış, veritabanı adı yanlış ya da PostgreSQL servisi kapalı demektir. Önce `.env` dosyasına bakın.
- `password authentication failed for user "cari_web"` / `role "cari_web" does not exist`: 1.3'teki 4. adım yapılmamış ya da şifre `.env` ile aynı değil.
- `extension "btree_gist" is not available`: PostgreSQL ek paketler olmadan kurulmuş; kurulumu "contrib" dahil yenileyin.
- `relation ... does not exist` (kur.sql sırasında): repo eksik çekilmiş; `git pull origin main` yapın. Örnek veri sırasında çıkıyorsa dosyalar sırasız çalıştırılmıştır, `db/ornek_veri_yukle.sql` kullanın.
- `already exists` (kur.sql sırasında): şema zaten kurulu; önce `db/sifirla.sql`.
- Türkçe karakterler bozuk görünüyorsa (Ã¼, Ä±): veritabanı UTF8 açılmamıştır (`\l` ile bakın) ya da dosya psql dışında başka kodlamayla çalıştırılmıştır. `kur.sql` ve `ornek_veri_yukle.sql` `\encoding UTF8` ile başlar.

---

## 2. Veri Sözlüğü ve Proje Dokümanları

- **Modül Bazlı Veri Sözlüğü (`docs/veri_sozlugu/`):** 13 modül ve 55 tablonun tüm sütun, veri tipi ve kısıt tanımları `docs/veri_sozlugu/` altındaki Markdown dosyalarında yazılıdır. Tablo yazarken yalnızca kendi modülünüzün dosyasını açıp oradaki sütun listesine birebir uyun.
- **Resmi Proje Belgeleri (`docs/`):**
  - `docs/Veritabani_Proje_Analiz_Formu.docx`
  - `docs/Ek_Veri_Sozlugu_ve_Uygulama_Plani_55_tablo.docx`
  - Tetikleyici, fonksiyon, prosedür ve görünümlerin listesi ve sahipleri: `docs/veri_sozlugu/00_nesneler.md`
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