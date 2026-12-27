# Savunma Notu — Yoldaş (Transfer, Sayım, Fatura Kesme, Ödeme)

> **Taslak.** Bu not, Yoldaş'ın nesnelerinin kaynak kodundan yönetici (Zekeriya) tarafından çıkarıldı. Yo-21 kartı notun **kendi sözlerinle** yazılmasını ister: Yoldaş notu okuyup düzeltmeli, kendi anlatımına çevirmeli ve sözlü provada her paragrafı ezbere değil anlayarak anlatabilmelidir. Bu yapılmadan kart kapanmış sayılmaz.

Tur 5 sahiplik değişikliğiyle bana geçen nesneler: üç tetikleyici, iki prosedür, bir görünüm.

## Nesne Özetleri

### 1. `trg_transfer_kontrol` (`Transfer_Detaylari` · `BEFORE INSERT OR UPDATE`)
Depolar arası transferin kalemi eklenirken ya da değiştirilirken kuralları denetler; hiçbir tabloya yazmaz. Kalem başka bir transfere taşınamaz. Kalem yalnızca transfer `TALEP` veya `ONAY` durumundayken eklenip değiştirilir; `YOLDA` iken yalnızca teslim alınan miktar ve hedef lokasyon girilebilir. İki depo aynı işletmeye ait olmalı, kaynak lokasyon transferin kaynak deposunda, hedef lokasyon hedef deposunda olmalıdır. Bunlardan biri bozulursa *"Transfer (…) farklı işletmelerin depoları arasında yapılamaz"* ya da *"Kaynak lokasyon … transferin kaynak deposunda değil"* gibi bir hatayla işlem geri alınır.

### 2. `trg_transfer_hareket` (`Depo_Transferleri` · `AFTER UPDATE OF durum`)
Transferin durumu değişince stok defterine yazar (`SECURITY DEFINER`, `Stok_Hareketleri`). `YOLDA`'ya geçişte her kalem için kaynak lokasyondan gönderilen miktar kadar `TRANSFER_CIKIS`; `TAMAM`'a geçişte hedef lokasyona teslim alınan miktar kadar `TRANSFER_GIRIS` yazar. Bakiyeyi kendisi değil `trg_stok_hareket_bakiye` günceller. Geçiş kuralı: `TAMAM`'a yalnızca `YOLDA`'dan gelinir; `YOLDA`'daki transfer iptal edilemez; `TAMAM` veya `IPTAL` olan transferin durumu değişmez. Kalemsiz transfer yola çıkamaz, teslim miktarı ya da hedef lokasyonu eksik kalem varken transfer tamamlanamaz. Kullanıcıyı `app.kullanici_id`'den okur, boşsa reddeder.

### 3. `trg_sayim_onay` (`Stok_Sayimlari` · `AFTER UPDATE OF durum`)
Sayım `ONAYLANDI` olunca her satırın farkı (sayılan − sistem) için `Stok_Hareketleri`'ne `SAYIM_FAZLA` ya da `SAYIM_EKSIK` hareketi yazar; farkı sıfır olan satıra hareket yazılmaz. Sayım satırlarındaki bütün lokasyonlar sayılan depoda olmalıdır, aksi halde *"Sayım (…) onaylanamaz: sayılan depoda olmayan lokasyon satırı var"*. Onaylanmış ya da iptal edilmiş sayımın durumu değişmez; düzeltme yeni bir sayımla yapılır. `app.kullanici_id` boşsa reddeder.

### 4. `sp_irsaliyelerden_fatura_kes(irsaliye[], kesim_tarihi, vade_gun)` (Prosedür)
Bir veya birden fazla onaylı irsaliyeden `TASLAK` fatura üretir (`Faturalar`, `Fatura_Detaylari`); cariye yazmaz, cari kaydı fatura onaylanınca `trg_fatura_onay_cari` açar. İrsaliyeler kilitlenir (`FOR UPDATE`), hepsi `ONAYLANDI` olmalı ve gönderen, alıcı ve tip aynı olmalıdır (*"İrsaliyeler tek faturada birleştirilemez"*). SEVK irsaliyesi SATIS, IADE irsaliyesi IADE faturası olur. Her kalemin faturalanmamış miktarı = teslim alınan (yoksa gönderilen) − iptal edilmemiş faturalardaki toplam; hiç kalmamışsa *"İrsaliyelerde faturalanacak kalem kalmamış"*. Fiyat `fn_efektif_birim_fiyat`, KDV `fn_gecerli_vergi_orani` ile sevk tarihine göre bulunur; mal fazlası 0 fiyatla yazılır.

### 5. `sp_odeme_kaydet(...)` (Prosedür)
Ödemeyi (`Odemeler`; kasa, banka hesabı ve çek/senet bağlantısıyla) ve fatura kapatmalarını (`Odeme_Kapatmalari`) **tek transaction'da** yazar. Her fatura için bir kapatma tutarı verilmeli; kapatma toplamı ödeme tutarını aşamaz (*"Kapatma toplamı (200) ödeme tutarını (100) aşamaz"*); kapatılan fatura onaylı ve ödemeyle aynı para biriminde olmalı. Döviz ödemesinde o tarihin kuru bulunamazsa reddeder. Ödemenin cari kaydını `trg_odeme_cari`, kapatma sınırlarını ayrıca `trg_odeme_kapatma_kontrol` korur.

### 6. `vw_transfer_fire` (Görünüm)
Transfer kalemi bazında gönderilen miktar, teslim alınan miktar, fire miktarı (gönderilen − teslim alınan) ve fire yüzdesini gösterir. Fire bir tabloda saklanmaz, iki sütunun farkından hesaplanır; mal teslim alınana kadar fire boş kalır. Örnek veride TRF-2027-0002'de 200 gönderilip 195 teslim alındı: fire 5 adet, %2,50.

---

## Beş Soru ve Cevap

**1. Transferi neden prosedür değil tetikleyiciyle stoğa yazıyoruz?**
Stok hareketi transferin durum değişikliğine bağlı. Tetikleyici sayesinde durumu kim, hangi programla değiştirirse değiştirsin hareket yazılır; unutulamaz, atlanamaz ve durum değişikliğiyle aynı transaction'da olduğu için yarım kalmaz.

**2. Fatura kesme ve ödeme neden prosedür?**
İkisi de çok adımlı işlem: birden fazla irsaliyeyi kilitleyip kalan miktarı hesaplamak, başlık ve kalemleri yazmak; ya da ödeme ve birden fazla kapatma satırını yazmak. Prosedür bu adımları tek çağrıda ve tek transaction'da yapar; biri hata verirse hiçbiri kaydedilmez.

**3. Transferde "gönderilen" ile "teslim alınan" farkı (fire) nerede tutulur?**
Ayrı bir sütunda tutulmaz. `Transfer_Detaylari`'nda iki miktar ayrı saklanır; fire `vw_transfer_fire` görünümünde farktan hesaplanır. Böylece türetilebilir veri tabloda tekrarlanmaz (3NF) ve iki miktar her zaman tutarlıdır.

**4. Sayım onaylanınca stok nasıl düzeltilir; neden bakiye doğrudan güncellenmez?**
Fark kadar `SAYIM_FAZLA`/`SAYIM_EKSIK` hareketi yazılır, bakiyeyi hareket tetikleyicisi günceller. Doğrudan güncelleme yapılsaydı farkın hangi sayımdan geldiği kaybolurdu; hareketin `sayim_detay_id`'si kaynak belgeyi gösterir.

**5. Aynı irsaliye iki kez faturalanabilir mi?**
Hayır. Prosedür faturalanmamış miktarı iptal edilmemiş faturalardaki toplamdan hesaplar; kalan yoksa reddeder (`db/testler/Yo_finans_testleri.sql`, Deneme 1). Fatura iptal edilirse miktar yeniden faturalanabilir hâle gelir.
