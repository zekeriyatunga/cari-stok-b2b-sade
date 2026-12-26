# Savunma Notu — Buğra (Stok ve Denetim)

Bu not, Tur 5 ve Tur 6 kapsamında geliştirdiğim ve sorumlu olduğum veritabanı nesnelerini (5 tetikleyici, 2 görünüm) hocaya kendi sözlerimle anlatmak için hazırlanmıştır.

## Nesne Özetleri

### 1. `trg_stok_hareket_bakiye` (`Stok_Hareketleri` · `AFTER INSERT`)
Stok defterine (`Stok_Hareketleri`) her yeni hareket eklendiğinde çalışır ve `Hareket_Tipleri` tablosundan hareketin yönünü (`+1` giriş, `-1` çıkış) okuyarak değişim miktarını hesaplar. `SECURITY DEFINER` ile `Stok_Bakiyeleri` tablosundaki ilgili `(varyant_id, lokasyon_id, lot_id)` satırının yalnızca `fiziksel_miktar` değerini günceller (`rezerve_miktar` ve hesaplanan `kullanilabilir_miktar` sütunlarına dokunmaz). Önce `UPDATE` dener; satır yoksa `INSERT ... ON CONFLICT ON CONSTRAINT uq_stok_bakiyeleri_varyant_lokasyon_lot` ile ekleme yapar (çıkışta tek adımlı `INSERT ... ON CONFLICT` önce `CHECK` kısıtına takılacağı için bu sıra bilinçlidir). Bakiye eksiye düşerse `chk_stok_bakiyeleri_fiziksel`, fiziksel miktar rezerve miktarın altına inerse `chk_stok_bakiyeleri_rezerve_fiziksel` kısıtı hata verir ve tüm işlem geri alınır.

### 2. `trg_defter_degistirilemez` (`Stok_Hareketleri` ve `Cari_Hareketler` · `BEFORE UPDATE OR DELETE`)
Stok ve cari defterlerindeki geçmiş kayıtların değiştirilmesini veya silinmesini koşulsuz olarak engeller. Hiçbir tabloya veri yazmaz; `TG_TABLE_NAME` ve `TG_OP` bilgilerini kullanarak hangi tabloda hangi işlemin reddedildiğini belirten bir `RAISE EXCEPTION` fırlatır. Aynı fonksiyon (`fn_defter_degistirilemez`) hem `Stok_Hareketleri` hem de `Cari_Hareketler` (`Zk-08`) tablosuna bağlandığı için tek yerden yönetilir. Hatalı bir hareket ancak yeni bir ters kayıt eklenerek düzeltilebilir.

### 3. `trg_irsaliye_stok` (`Irsaliye_Detaylari` · `AFTER INSERT` ve `AFTER UPDATE OF teslim_alinan_miktar`)
İrsaliye satırı eklendiğinde kaynak lokasyon doluysa çıkış hareketi (`SEVK` için `SATIS_CIKIS`, `IADE` için `IADE_CIKIS`) yazar; `SEVK` irsaliyesinde sipariş kalemine bağlı aktif rezervasyonu çıkış hareketinden önce `SEVK` durumuna çeker ki tüm rezerve stok sevk edilirken `rezerve <= fiziksel` kısıtı ihlal edilmesin. Mal kabul sırasında `teslim_alinan_miktar` boştan (`NULL`) pozitif bir değere geçtiğinde ve hedef lokasyon doluysa giriş hareketi (`SEVK` için `ALIS_GIRIS`, `IADE` için `IADE_GIRIS`) üretir. `SECURITY DEFINER` ile `Stok_Hareketleri` ve `Stok_Rezervasyonlari` tablolarına yazar. Oturumda `app.kullanici_id` ayarlı değilse veya çıkışta bakiye yetersizse hata verip işlemi geri alır.

### 4. `trg_sevk_uygunluk` (`Irsaliye_Detaylari` · `BEFORE INSERT`)
Mal sevk edilmeden hemen önce sevkiyat uygunluk kurallarını denetler ve hiçbir tabloya yazmaz. Varyanttan ürüne, üründen kategoriye giderek kuralları ayrı `IF ... THEN RAISE EXCEPTION` bloklarıyla kontrol eder: (1) kategori `lot_zorunlu_mu = TRUE` iken `lot_id` boşsa, (2) kategori `skt_zorunlu_mu = TRUE` iken lotun son kullanma tarihi boşsa, (3) lotun `kalite_durumu` değeri `'ONAYLI'` değilse (`KARANTINA` veya `RED`), (4) son kullanma tarihi `CURRENT_DATE` öncesindeyse ve (5) aynı sipariş kalemi için iptal/iade hariç toplam sevk miktarı sipariş miktarını aşıyorsa işlemi reddeder.

### 5. `trg_audit_log` (`Siparisler`, `Faturalar`, `Urun_Varyantlari`, `Musteri_Ozel_Fiyatlar`, `Cari_Risk_Limitleri` · `AFTER UPDATE OR DELETE`)
Beş kritik tabloda yapılan her güncelleme ve silme işleminin izini `SECURITY DEFINER` ile `Sistem_Loglari` tablosuna yazar. Tek bir fonksiyon (`fn_audit_log`) beş tabloya ayrı ayrı bağlanır; `TG_TABLE_NAME` tablo adını, `TG_OP` işlem türünü (`UPDATE`/`DELETE`), `TG_ARGV[0]` birincil anahtar sütun adını (`siparis_id`, `fatura_id`, `varyant_id`, `ozel_fiyat_id`, `risk_id`) ve `current_setting('app.kullanici_id', true)` işlemi yapan kullanıcıyı verir. Eski ve yeni satır `to_jsonb(OLD)` ve `to_jsonb(NEW)` ile `JSONB` olarak saklanır; `DELETE` işleminde `yeni_veri` boş (`NULL`) kalır.

### 6. `vw_depo_stok` (Görünüm)
`Stok_Bakiyeleri` → `Depo_Lokasyonlari` → `Depo_Bolgeleri` → `Depolar` → `Isletme_Subeleri` ve ürün/varyant/birim tablolarını birleştirerek depo ve varyant bazında `fiziksel_miktar`, `rezerve_miktar` ve `kullanilabilir_miktar` toplamlarını döner. Veri saklamaz, hiçbir tabloya yazmaz ve sorgulandığı anda güncel toplamı hesaplar. Flask stok bakiyesi listesi ekranı (`Bu-15`) doğrudan tabloya değil bu görünüme bakar; bu sayede işletme ve depo filtrelemesi güvenli ve tek yerden yapılır.

### 7. `vw_fefo_envanter` (Görünüm)
`Stok_Bakiyeleri` ile `Parti_Lotlar` ve depo/lokasyon tablolarını birleştirerek yalnızca `kullanilabilir_miktar > 0`, `kalite_durumu = 'ONAYLI'` ve son kullanma tarihi geçmemiş lotları döner. Sonuçlar `son_kullanma_tarihi ASC NULLS LAST, lot_id ASC` sırasıyla gelir; böylece son kullanma tarihi en yakın olan lot en üstte görünür (FEFO: *First Expired, First Out*). Hiçbir tabloya yazmaz; sipariş onayı tetikleyicisi (`trg_siparis_onay` / `Zk-03`) rezervasyon yaparken bu görünümü kullanarak raf ömrü dolmak üzere olan partileri önce tüketir.

---

## Beş Soru ve Cevap

**1. Stok bakiyesini neden doğrudan güncellemiyoruz, sadece hareket ekliyoruz?**
Çünkü doğrudan `UPDATE` yapıldığında stokun nereden, ne zaman, kim tarafından ve hangi belgeyle değiştiği kaybolur. Tüm değişimler `Stok_Hareketleri` defterine kayıt eklenerek yapıldığında tam denetim izi korunur, `trg_stok_hareket_bakiye` bakiyeyi tutarlı tutar ve uygulama rolü (`cari_app`) defterlere doğrudan yazamaz.

**2. İrsaliye satırı eklenince gönderen ve alıcı depoda stok nasıl değişir?**
`Irsaliye_Detaylari` eklendiğinde `kaynak_lokasyon_id` doluysa gönderen depodan çıkış hareketi (`SEVK` ise `SATIS_CIKIS`, `IADE` ise `IADE_CIKIS`) yazılır ve varsa aktif rezervasyon önce `SEVK` durumuna çekilir. Mal kabulde `teslim_alinan_miktar` boştan pozitif bir değere güncellendiğinde ve `hedef_lokasyon_id` doluysa alıcı depoya giriş hareketi (`SEVK` ise `ALIS_GIRIS`, `IADE` ise `IADE_GIRIS`) yazılır. İki tarafın stok hareketi böylece gerçek fiziksel zamana göre oluşur.

**3. Defter kayıtları neden değiştirilemez; bir hata nasıl düzeltilir?**
`Stok_Hareketleri` ve `Cari_Hareketler` muhasebe/envanter defteridir; geçmiş bir satırın güncellenmesi veya silinmesi bakiye tutarlılığını ve denetim güvenilirliğini bozar. `trg_defter_degistirilemez` her `UPDATE` ve `DELETE` denemesini reddeder. Bir hata fark edildiğinde eski satıra dokunulmaz, zıt yönlü yeni bir ters kayıt eklenerek net etki sıfırlanır.

**4. `trg_sevk_uygunluk` kuralları neden `CHECK` kısıtı yerine tetikleyiciyle yazıldı?**
`CHECK` kısıtları yalnızca aynı satırdaki sütunlara bakabilir; başka tablodan veri okuyamaz. Sevkiyat uygunluk kuralları ise ürünün kategorisindeki `lot_zorunlu_mu` / `skt_zorunlu_mu` bayraklarını, `Parti_Lotlar` tablosundaki kalite durumunu ve SKT'yi, ayrıca aynı sipariş kalemine ait önceki tüm irsaliye satırlarının toplamını kontrol etmeyi gerektirir. Bu nedenle `BEFORE INSERT` tetikleyicisi kullanılır.

**5. `trg_audit_log` eski ve yeni veriyi neden `JSONB` olarak saklar ve `Sistem_Loglari`'nda neden yabancı anahtar (FK) yoktur?**
Tek bir denetim tablosu birbirinden tamamen farklı sütun yapılarına sahip beş ayrı tabloyu (`Siparisler`, `Faturalar`, `Urun_Varyantlari`, `Musteri_Ozel_Fiyatlar`, `Cari_Risk_Limitleri`) izler. `JSONB` sayesinde her tablonun tüm sütunları şema değişikliğine gerek kalmadan saklanır ve sorgulanabilir. Polimorfik referans (`tablo_adi` + `kayit_id`) kullanıldığı için tek bir FK tanımlanamaz; ayrıca silinen bir kaydın denetim izinin FK engeline takılmadan kalması gerekir.
