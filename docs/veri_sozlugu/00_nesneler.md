# Tetikleyiciler, fonksiyonlar, prosedürler ve görünümler

Bu dosya veri sözlüğünün 4. ve 5. bölümlerinin kopyasıdır (55 tabloya sadeleştirilmiş hâli). Her nesnenin sahibi sütunda yazılıdır.

## Tetikleyiciler (19)

- **trg_kategori_dongu_engel** — Kategoriler BEFORE INSERT/UPDATE. Üst kategori zincirinde kaydın kendisi varsa (özyinelemeli sorgu) işlemi reddeder. *(Sahibi: Yoldas)*
- **trg_fiyat_gecmisi** — Urun_Varyantlari AFTER UPDATE OF liste_fiyati. Eski ve yeni fiyatı Urun_Fiyat_Gecmisi'ne yazar. *(Sahibi: Yoldas)*
- **trg_stok_hareket_bakiye** — Stok_Hareketleri AFTER INSERT. Hareket tipinin yönüne göre Stok_Bakiyeleri satırını ekler/günceller (tek fiziksel değişim noktası). Fiziksel miktar eksiye düşerse CHECK hatası işlemi geri alır. *(Sahibi: Bugra)*
- **trg_defter_degistirilemez** — Stok_Hareketleri ve Cari_Hareketler BEFORE UPDATE/DELETE. Değişikliği reddeder; düzeltme ters kayıtla yapılır. *(Sahibi: Bugra)*
- **trg_sevk_uygunluk** — Irsaliye_Detaylari BEFORE INSERT. Kategori lot/SKT zorunluluğu, lot RED veya KARANTINA, SKT geçmiş ve sevk toplamının sipariş miktarını aşması durumlarında reddeder. *(Sahibi: Bugra)*
- **trg_irsaliye_stok** — Irsaliye_Detaylari AFTER INSERT / AFTER UPDATE OF teslim_alinan_miktar. Kaynak lokasyondan SATIS_CIKIS/IADE_CIKIS, mal kabulde hedef lokasyona ALIS_GIRIS/IADE_GIRIS hareketi yazar; ilgili rezervasyonu SEVK yapar. *(Sahibi: Bugra)*
- **trg_transfer_kontrol** — Transfer_Detaylari BEFORE INSERT/UPDATE. Lokasyonlar transferin kaynak/hedef deposuna ait olmalı, iki depo aynı işletmede olmalı. Kalem yalnızca TALEP ve ONAY durumunda eklenip değiştirilir; YOLDA iken sadece teslim alınan miktar ve hedef lokasyon girilir. *(Sahibi: Yoldas)*
- **trg_transfer_hareket** — Depo_Transferleri AFTER UPDATE OF durum. YOLDA: gönderilen miktar kadar TRANSFER_CIKIS; TAMAM: teslim alınan kadar TRANSFER_GIRIS. TAMAM'a yalnızca YOLDA'dan geçilir, yoldaki transfer iptal edilemez. Kullanıcıyı `app.kullanici_id`'den okur, boşsa reddeder. *(Sahibi: Yoldas)*
- **trg_sayim_onay** — Stok_Sayimlari AFTER UPDATE OF durum. ONAYLANDI olduğunda fark kadar SAYIM_FAZLA veya SAYIM_EKSIK hareketi üretir; satırlardaki lokasyonlar sayılan depoda olmalı. Onaylanan ya da iptal edilen sayımın durumu değişmez. Kullanıcıyı `app.kullanici_id`'den okur, boşsa reddeder. *(Sahibi: Yoldas)*
- **trg_audit_log** — Siparisler, Faturalar, Urun_Varyantlari, Musteri_Ozel_Fiyatlar, Cari_Risk_Limitleri AFTER UPDATE/DELETE. Eski ve yeni satırı JSONB olarak Sistem_Loglari'na yazar. *(Sahibi: Bugra)*
- **trg_siparis_onay** — Siparisler AFTER UPDATE OF durum_id. Rezerve eden duruma geçişte kalemleri FEFO sırasıyla SELECT … FOR UPDATE ile rezerve eder, yetersizlikte işlemi geri alır; iptalde rezervasyonları IPTAL yapar. *(Sahibi: Zekeriya)*
- **trg_siparis_durum_tarihce** — Siparisler AFTER UPDATE OF durum_id. Geçişi Siparis_Durum_Tarihcesi'ne yazar. Kullanıcıyı `app.kullanici_id` oturum değişkeninden okur, boşsa işlemi reddeder. *(Sahibi: Zekeriya)*
- **trg_rezervasyon_bakiye** — Stok_Rezervasyonlari AFTER INSERT/UPDATE/DELETE. İlgili (varyant, lokasyon, lot) bakiye satırının rezerve_miktar değerini AKTIF rezervasyonların toplamından yeniden hesaplar; varyant sipariş kaleminden okunur. Bakiye satırı olmayan yerden AKTIF rezervasyonu reddeder, fiziksel miktarı aşan rezervi CHECK kısıtı reddeder. *(Sahibi: Zekeriya)*
- **trg_belge_toplam** — Teklif_Detaylari, Siparis_Detaylari, Fatura_Detaylari AFTER INSERT/UPDATE/DELETE. Başlıktaki genel_toplam'ı kalemlerden yeniden hesaplar (istisna a); belge tipini TG_TABLE_NAME ile ayırır. İskonto düşülmüş, KDV dahil tutardır; faturada tevkifat oranı kadar KDV düşülür (matrah x (1 + KDV x (1 - tevkifat))). *(Sahibi: Zekeriya)*
- **trg_cari_risk_kontrol** — Siparisler BEFORE UPDATE OF durum_id. Onaya geçişte vw_cari_risk_durumu ile limiti kontrol eder; siparis_engelle_mi ise reddeder, değilse uyarı (NOTICE) verir. *(Sahibi: Emin)*
- **trg_fatura_onay_cari** — Faturalar AFTER UPDATE OF durum. ONAYLANDI: tek cari kayıt (SATIS, FIYAT_FARKI, KUR_FARKI alıcıya borç; IADE eski satıcıya karşı alacak). IPTAL: onaydaki kaydın tek ters kaydı. Kalemsiz (toplamı sıfır) fatura onaylanamaz; onaylı fatura taslağa, iptal edilmiş fatura başka duruma dönemez. *(Sahibi: Zekeriya)*
- **trg_odeme_cari** — Odemeler AFTER INSERT / UPDATE OF durum. ONAYLANDI ödeme için parayı alan (alacaklı) ile ödeyen (borçlu) arasına alacak kaydı açar; iptalde tek ters kayıt yazar. İptal edilmiş ödeme yeniden onaylanamaz. *(Sahibi: Zekeriya)*
- **trg_odeme_kontrol** — Odemeler BEFORE INSERT/UPDATE. Ödeme yöntemi çek/senet gerektiriyorsa cek_senet_id dolu, gerektirmiyorsa boş olmalı; seçilen kasa şubesi üzerinden ödeyen (veya alan) işletmeye ait olmalı; kasa ve banka hesabının para birimi ödemenin para birimiyle aynı olmalı. Bakiye kontrolü yapmaz. *(Sahibi: Emin)*
- **trg_odeme_kapatma_kontrol** — Odeme_Kapatmalari BEFORE INSERT/UPDATE. Kapatma toplamı ödeme tutarını, fatura için kapatılan toplam fatura tutarını aşamaz; taraflar aynı olmalı. *(Sahibi: Emin)*

## Fonksiyonlar, prosedürler, görünümler

- **fn_kimlik_dogrula(kullanici_adi, sifre)** (Fonksiyon) — `SECURITY DEFINER` ile `Kullanicilar.sifre_hash` üzerinden giriş doğrulaması yapar; aktif kullanıcının kimlik, işletme (`app.isletme_id`) ve rol bilgilerini döndürür, `son_giris` alanını günceller. *(Sahibi: Zekeriya)*
- **fn_birim_cevir(urun, birim, miktar)** (Fonksiyon) — Miktarı ürünün temel birimine çevirir. *(Sahibi: Yoldas)*
- **fn_gecerli_vergi_orani(vergi, tarih)** (Fonksiyon) — Tarihte yürürlükteki oranı döndürür. *(Sahibi: Yoldas)*
- **fn_efektif_birim_fiyat(satici, alici, varyant, birim, miktar, tarih)** (Fonksiyon) — İki katman: 1) o tarihte geçerli müşteriye özel fiyat, 2) varyantın liste fiyatı. İstenen birim temel birim değilse fiyat temel birimde bulunup birim çarpanıyla çevrilir. *(Sahibi: Yoldas)*
- **sp_stok_hareketi_yaz(lokasyon, varyant, lot, yon, miktar, birim_maliyet)** (Prosedür) — Stok giriş/çıkış ekranı için `SECURITY DEFINER` yetkisiyle elle yapılan düzeltmeyi kaynak belgesiyle yazar: ONAYLANDI bir SPOT sayım (MAN-000123), sayım satırı (sistem = fiziksel, sayılan = sistem ± miktar) ve SAYIM_FAZLA/SAYIM_EKSIK hareketi tek transaction'da. Kullanıcı `app.kullanici_id`'den okunur; lokasyon kullanıcının işletmesine ait olmalı, çıkış kullanılabilir miktarı aşamaz. İrsaliye hareketleri trg_irsaliye_stok ile yazılır. *(Sahibi: Zekeriya)*
- **sp_tekliften_siparis_olustur(teklif)** (Prosedür) — KABUL edilen teklifi sipariş ve kalemlerine çevirir, teklifi SIPARIS yapar. Siparişi oluşturan kişi `app.kullanici_id` değişkeninden okunur. *(Sahibi: Zekeriya)*
- **sp_irsaliyelerden_fatura_kes(irsaliye[], kesim_tarihi, vade_gun)** (Prosedür) — Gönderen, alıcı ve tipi aynı olan onaylı irsaliyelerin faturalanmamış miktarından TASLAK fatura üretir (SEVK → SATIS, IADE → IADE); cariye yazmaz. Kalan miktar = teslim alınan (yoksa gönderilen) – iptal edilmemiş faturalardaki toplam. Fiyat fn_efektif_birim_fiyat, KDV fn_gecerli_vergi_orani ile sevk tarihine göre bulunur; mal fazlası 0 fiyatla yazılır. *(Sahibi: Yoldas)*
- **sp_odeme_kaydet(odeyen, alan, yontem, para_birimi, tutar, tarih, fatura[], kapatma_tutari[], kasa/hesap/çek ...)** (Prosedür) — Ödemeyi (kasa/banka hesabı ve çek/senet bağlantısıyla) ve fatura kapatmalarını tek transaction'da yazar. Kapatma toplamı ödeme tutarını aşamaz; kapatılan fatura onaylı ve ödemeyle aynı para biriminde olmalı. Cari kaydını trg_odeme_cari açar. *(Sahibi: Yoldas)*
- **vw_depo_stok** (Görünüm) — Depo ve varyant bazında fiziksel, rezerve ve kullanılabilir miktar. *(Sahibi: Bugra)*
- **vw_fefo_envanter** (Görünüm) — Kullanılabilir stok, SKT'ye göre sıralı (rezervasyon kaynağı). *(Sahibi: Bugra)*
- **vw_transfer_fire** (Görünüm) — Transfer kalemi bazında gönderilen – teslim alınan farkı ve yüzdesi; mal teslim alınana kadar fire boştur. *(Sahibi: Yoldas)*
- **vw_siparis_sevk_durumu** (Görünüm) — Sipariş kalemi bazında sipariş edilen, sevk edilen ve kalan miktar (ürünün temel biriminde, fn_birim_cevir ile); iptal edilmiş ve iade irsaliyeleri sevk sayılmaz, fazla sevk ayrı sütunda. *(Sahibi: Zekeriya)*
- **vw_fatura_odeme_durumu** (Görünüm) — Fatura bazında kapatılan ve kalan tutar, vade durumu. *(Sahibi: Emin)*
- **vw_cari_bakiye / vw_cari_risk_durumu** (Görünüm) — Firma çifti bazında bakiye; limit, açık risk ve kalan limit. *(Sahibi: Emin)*
- **vw_cari_yaslandirma** (Görünüm) — Açık alacakların 0–30, 31–60, 61–90, 90+ gün dağılımı. *(Sahibi: Emin)*
- **vw_kasa_banka_bakiye / vw_cek_senet_portfoy** (Görünüm) — Kasa ve banka hesabı bakiyeleri Odemeler'deki ödeyen/alan kasa ve hesap sütunlarından; çek/senet portföyü Cek_Senetler.durum ve alacaklı işletmeden. *(Sahibi: Emin)*
- **vw_ortalama_maliyet** (Görünüm) — İşletme ve varyant bazında ağırlıklı ortalama maliyet: giriş hareketlerinde SUM(miktar × birim_maliyet) / SUM(miktar). Transfer girişleri ve maliyeti yazılmamış girişler sayılmaz. *(Sahibi: Yoldas)*
- **mv_satis_karlilik** (Materialized view) — Satan işletme, ay, kategori ve marka bazında KDV hariç satış (TL), maliyet ve brüt kâr; onaylı SATIS faturalarının irsaliyeye bağlı kalemlerinden. Maliyeti bilinmeyen ürün varsa kâr boş kalır. `REFRESH MATERIALIZED VIEW mv_satis_karlilik` ile yenilenir. *(Sahibi: Yoldas)*

## Yetkiler (db/05_yetkiler)

- **cari_app** (Grup rolü, NOLOGIN) — Flask bu role üye bir giriş rolüyle (ör. cari_web) bağlanır, süper kullanıcıyla bağlanmaz. Bütün tablo ve görünümleri okur, `Kullanicilar.sifre_hash` hariç. Belgeleri (teklif, sipariş, irsaliye, fatura, ödeme, transfer, sayım) ve ürün/varyant/özel fiyat/lot kayıtlarını ekler ve günceller; `genel_toplam` sütununu güncelleyemez. Stok ve cari defterlerine, rezervasyon, tarihçe ve günlük tablolarına doğrudan yazamaz; bunlara yalnızca SECURITY DEFINER tetikleyiciler ve prosedürler yazar. Tetikleyici olmayan fonksiyon ve prosedürlerde EXECUTE yalnızca cari_app'e açıktır (PUBLIC'ten alınır). *(Sahibi: Zekeriya)*
