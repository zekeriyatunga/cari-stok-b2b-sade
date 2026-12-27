# Emin Sağlam — Veritabanı Savunma Notu (M13 Finans ve Cari / Em-16)

Bu belge, `cari-stok-b2b-sade` projesi kapsamında geliştirdiğim **M13 Finans ve Cari** modülü tabloları, tetikleyicileri, görünümleri ve örnek veri/test çalışmalarının teknik özetini içerir.

---

## 1. Sorumluluk Alanındaki 10 Nesne

### 1. `Odemeler` (Tablo)
İşletmeler arası nakit, havale/EFT veya diğer ödeme yöntemleriyle yapılan tahsilat ve ödemeleri tutan ana finans tablosudur. Ödeyen ve alan işletme kimlikleri, ödeme yöntemi, para birimi, tutar, kur değeri, ödeme tarihi ve durum (`ONAYLANDI`, `IPTAL` vb.) bilgilerini barındırır. Fatura kapatma kayıtları ve cari bakiye hesaplamaları bu tablo üzerinden beslenir.

### 2. `Odeme_Kapatmalari` (Ara Tablo)
`Odemeler` ile `Faturalar` arasındaki çoka-çok (N:M) ilişkiyi kuran bağlantı tablosudur. Bir ödemenin birden fazla faturayı (örneğin `ODM-2027-0004` ile `FTR2026000001` tam ve `FTR2026000002` kısmi kapanması) veya bir faturanın birden fazla ödemeyle kapatılabilmesini sağlar. Kapatılan tutar bilgisi bu tabloda tutularak kısmi ve tam ödeme takibi yapılır.

### 3. `Cari_Risk_Limitleri` (Tablo)
Alacaklı (satıcı) ve borçlu (alıcı) işletme çifti ile para birimi bazında tanımlanan kredi/risk limitlerini saklar. `toplam_limit` alanı izin verilen maksimum açık bakiye sınırını, `siparis_engelle_mi` bayrağı ise limit aşıldığında siparişin doğrudan engellenip engellenmeyeceğini veya yalnızca uyarı verilip verilmeyeceğini belirler.

### 4. `Cek_Senetler` (Tablo)
Vadeli ödeme aracı olarak kullanılan çek ve senet evraklarının takibini sağlar. Evrak tipi, alacaklı işletme, para birimi, tutar, vade tarihi ve evrak durumu (`PORTFOYDE`, `TAHSILDE` vb.) gibi alanları tutarak portföy özetlerine veri kaynağı oluşturur.

### 5. `trg_odeme_kapatma_kontrol` / `fn_odeme_kapatma_kontrol()` (Tetikleyici)
`Odeme_Kapatmalari` tablosu üzerinde `BEFORE INSERT OR UPDATE` aşamasında çalışan bütünlük tetikleyicisidir. İptal edilmiş (`IPTAL`) ödemelerle fatura kapatılmasını engeller; taraf uyumunu (`ödeyen = fatura alıcısı`, `alan = fatura düzenleyeni`) doğrular; ayrıca iptal ödemeleri hariç tutarak toplam kapatma tutarının ne ödeme tutarını ne de fatura genel toplamını aşmasına izin vermez.

### 6. `trg_cari_risk_kontrol` / `fn_cari_risk_kontrol()` (Tetikleyici)
`Siparisler` tablosunda `genel_toplam`, `alici_isletme_id`, `satici_isletme_id`, `para_birimi_id` ve `durum_id` değişimlerinde çalışan risk kontrol tetikleyicisidir. Sipariş durumunun `Siparis_Durumlari.stok_rezerve_eder_mi = TRUE` olduğu durumlarda `vw_cari_bakiye` üzerinden mevcut bakiyeyi okur; yeni bakiye `toplam_limit` değerini aşarsa `siparis_engelle_mi = TRUE` iken `RAISE EXCEPTION` ile işlemi durdurur, `FALSE` iken `RAISE NOTICE` ile uyarı üretir.

### 7. `vw_cari_bakiye` (Görünüm)
Alacaklı işletme, borçlu işletme ve para birimi bazında toplam borç, toplam alacak ve net bakiye değerlerini özetleyen görünümdür. Cari hesap ekstreleri ve `trg_cari_risk_kontrol` tetikleyicisinin güncel bakiye kontrolü bu görünümden beslenir.

### 8. `vw_cari_yaslandirma` (Görünüm)
Açık cari bakiyelerin vade durumuna göre dağılımını gösteren yaşlandırma raporudur. Vadesi gelmemiş tutarlar ile 1–30, 31–60, 61–90 ve 90+ gün gecikmiş bakiyeleri ayrı sütunlarda raporlayarak tahsilat riskinin hızlı izlenmesini sağlar.

### 9. `vw_fatura_odeme_durumu` (Görünüm)
Her faturanın `genel_toplam`, onaylı ödemelerle kapatılan `odenen_tutar`, `kalan_tutar` ve hesaplanan `odeme_durumu` bilgilerini döndürür. Fatura durumuna, kapanan tutara ve vade tarihine göre `IPTAL`, `KAPALI`, `GECIKTI`, `KISMI` veya `ACIK` durumlarını dinamik olarak üretir.

### 10. `vw_cek_senet_portfoy` (Görünüm)
Çek ve senetlerin alacaklı işletme, evrak tipi, para birimi ve durum bazında adet, toplam tutar, en yakın vade ve en uzak vade özetini veren görünümdür. Yalnızca aktif portföyü yansıtması için `WHERE cs.durum IN ('PORTFOYDE', 'TAHSILDE')` filtresiyle sınırlandırılmıştır.

---

## 2. Olası Savunma Soruları ve Cevaplar

**S1: `Odeme_Kapatmalari` neden ayrı bir ara tablo olarak tasarlandı?**  
Gerçek B2B ticarette bir ödeme birden fazla faturayı kapatabileceği gibi (örneğin `5000.00 TL` tutarındaki `ODM-2027-0004` ödemesinin iki faturaya dağıtılması), bir fatura da parça parça birden fazla ödemeyle kapatılabilir. Bu çoka-çok (N:M) ilişkiyi veri tekrarı olmadan ve tutar bütünlüğünü koruyarak modellemek için ayrı bir ara tablo gerekir.

**S2: `trg_odeme_kapatma_kontrol` tetikleyicisinde `UPDATE` işlemi sırasında eski satır neden toplamdan çıkarılır?**  
Mevcut bir kapatma satırının tutarı güncellenirken `SUM(ok.tutar)` sorgusu o satırın eski değerini de toplama dahil ederse, `eski + yeni` toplanarak mükerrer sayım oluşur ve geçerli bir güncelleme yanlışlıkla limit aşımı hatası verir. `NOT (TG_OP = 'UPDATE' AND ok.odeme_id = OLD.odeme_id AND ok.fatura_id = OLD.fatura_id)` koşuluyla bu çift sayım önlenir.

**S3: İptal edilmiş (`IPTAL`) ödemeler kapatma ve fatura durumu hesaplarına neden dahil edilmez?**  
İptal edilen bir ödeme gerçekte gerçekleşmemiş sayılır. Hem `trg_odeme_kapatma_kontrol` içinde `o.durum <> 'IPTAL'` koşuluyla hem de `vw_fatura_odeme_durumu` görünümünde `CASE WHEN o.durum = 'ONAYLANDI'` koşuluyla iptal kayıtları dışlanarak faturanın yanlışlıkla kapalı görünmesi engellenir.

**S4: `trg_cari_risk_kontrol` neden tüm sipariş durumlarında değil de yalnızca `stok_rezerve_eder_mi = TRUE` olanlarda çalışıyor?**  
Taslak veya henüz onaylanmamış/stok ayırmayan siparişler işletme açısından kesinleşmiş bir risk oluşturmaz. Kontrolü yalnızca stok rezerve eden durumlarla sınırlamak hem gereksiz bloklamaları önler hem de iş kurallarına uygun risk yönetimi sağlar.

**S5: `vw_fatura_odeme_durumu` görünümünde kalan tutarı ayrı bir sütun olarak tutmak yerine neden view içinde hesaplıyoruz?**  
Kalan tutar ve ödeme durumu (`KAPALI`, `KISMI`, `GECIKTI`, `ACIK`, `IPTAL`), fatura toplamı ile onaylı kapatma kayıtlarından türetilebilen verilerdir. Fiziksel sütun olarak tutmak senkronizasyon bozulması riski yaratır; görünüm üzerinden anlık hesaplamak her zaman güncel ve tutarlı sonuç verir.
