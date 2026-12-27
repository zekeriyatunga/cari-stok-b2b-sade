# Sunum akışı ve demo senaryosu (Tur 6 · Zk-12)

Hocanın karşısında anlatılacak sabit akış. Süreler 20 dakikalık sunuma göre yazıldı; asıl süre öğrenilince her bölüm aynı oranla kısaltılır. ★ işaretli anlar sunumun en güçlü kısmıdır, kısaltılmaz.

## Akış

| # | Bölüm | Süre | Anlatan | Ne gösterilir |
|---|---|---|---|---|
| 1 | Problem | 2 dk | Zekeriya | Kopuk Excel'ler: aynı partiyi iki hastaneye satan distribütör, uyuşmayan cari bakiyeler, SKT'si geçmiş ürünün sevki (Analiz Formu, bölüm 2). |
| 2 | Şema ve modül haritası | 3 dk | Zekeriya | 13 modül, 55 tablo, 141 FK (Analiz Formu Şekil 3). Tablo numarası = kurulum sırası; her FK kendinden önceki tabloyu gösterir. Merkez: Isletmeler, Urun_Varyantlari, Depo_Lokasyonlari; stok her zaman varyant–lokasyon–lot üçlüsüyle tutulur. |
| 3 | Bilinçli 3NF istisnaları | 3 dk | dört kişi, birer istisna | Aşağıdaki tablo. Her biri "neden güvenli?" sorusuyla anlatılır. |
| 4 | Canlı demo | 8 dk | adım sahipleri | `psql -f db/testler/E2E_demo.sql` (Zk-10). Akış adımları ve ★ ret anları aşağıda. |
| 5 | Flask ekranı | 3 dk | Yoldaş, Zekeriya | Uygulama `cari_web` (cari_app üyesi, kısıtlı rol) ile bağlanır. Giriş → sipariş listesi ve yeni sipariş → stok bakiyesi → ürün ekleme; hatalı üründe veritabanının hata mesajı ekranda görünür. |
| 6 | Kapanış ve sorular | 1 dk + | Zekeriya | Tek cümle: "Kurallar veritabanında; uygulama atlansa da veri bozulmaz." Soruları ilgili nesnenin sahibine yönlendir. |

## 3NF istisnaları (bölüm 3)

| İstisna | Nerede | Neden güvenli | Anlatan |
|---|---|---|---|
| (a) Belge başlık toplamı | Teklifler, Siparisler, Faturalar.genel_toplam | Yalnızca `trg_belge_toplam` kalemlerden hesaplar; `cari_app` bu sütunu güncelleyemez. | Zekeriya |
| (b) Defter ve önbellek | Stok_Bakiyeleri; Stok_Hareketleri ve Cari_Hareketler | Bakiye yalnızca hareketten türer (`trg_stok_hareket_bakiye`); defterler `trg_defter_degistirilemez` ile UPDATE/DELETE'e kapalı, hata ters kayıtla düzeltilir. | Buğra (stok), Emin (cari) |
| (c) Bileşik FK ile korunan fazlalık | Irsaliye_Detaylari.varyant_id | Siparişsiz sevk için gerekli; (siparis_detay_id, varyant_id) bileşik FK'si sipariş kalemiyle çelişmesini imkânsız kılar. | Yoldaş |
| (d) JSONB ve polimorfik referans | Sistem_Loglari | Yalnızca okuma amaçlı denetim kaydı; `trg_audit_log` yazar, uygulama yazamaz. | Buğra |

Bunların dışında türetilebilir sütun yok: sevk edilen/kalan miktar, ödenen tutar, kasa, banka ve cari bakiyeler, çekin kimde olduğu görünümlerle hesaplanır.

## Canlı demo (bölüm 4)

| Adım | Ne olur | Anlatan |
|---|---|---|
| 1–2 | Teklif KABUL → `sp_tekliften_siparis_olustur` ile TASLAK sipariş; teklif SIPARIS olur, ikinci kez çevrilemez. | Zekeriya |
| 3 | Onay → `trg_siparis_onay_risk` limiti, `trg_siparis_onay` stoğu FEFO ile ayırır; kullanılabilir 1150 → 850. | Zekeriya |
| ★ R1 | **Aynı stok iki müşteriye satılamaz:** 1000 adetlik ikinci sipariş onaylanamaz, "eksik 150". Bakiye satırları `FOR UPDATE` ile kilitlenir. | Zekeriya |
| ★ R2 | **Kredi limiti:** limit 20.000'e düşürülünce aynı onay reddedilir; limit değişikliği Sistem_Loglari'na düşer. | Emin |
| 4 | İrsaliye → `trg_sevk_uygunluk` kontrol, `trg_irsaliye_stok` SATIS_CIKIS yazar; rezervasyon SEVK, fiziksel 850. | Buğra |
| ★ R3 | **Karantinadaki lot sevk edilemez.** | Buğra |
| 5–6 | `sp_irsaliyelerden_fatura_kes` → TASLAK fatura; onayda `trg_fatura_onay_cari` tek cari kayıt yazar (UNIQUE (fatura_id, ters_kayit_mi)). | Yoldaş (kesim), Zekeriya (onay) |
| 7 | `sp_odeme_kaydet` → ödeme ve kapatma tek transaction'da; `vw_fatura_odeme_durumu` = ODENDI. | Yoldaş |
| ★ R4 | **Ödemeden fazla kapatma:** prosedür atlanıp doğrudan tabloya yazılsa bile `trg_odeme_kapatma_kontrol` reddeder. | Emin |
| 8 | Stok bakiyesi = hareket toplamı (850 = 850); betik ROLLBACK ile biter, tekrar oynatılabilir. | Buğra |

**Ret anlarında söylenecek tek cümle:** "Bu hatayı uygulama değil veritabanı verdi; Flask'tan, pgAdmin'den ya da başka bir programdan gelse de aynı sonuç."

**Yedek plan:** Canlı bağlantı sorun çıkarırsa `db/yedek/cari_stok_ornek_veri.sql` ile veritabanı bir dakikada kurulur; o da olmazsa demo çıktısı `E2E_demo.sql` içindeki "Beklenen" ve "Hata" yorumlarından okunur. Sunumdan önce demo makinesinde `sifirla → kur → ornek_veri_yukle → E2E_demo` bir kez baştan sona çalıştırılır.

## Rol dağılımı

| Kişi | Anlattığı bölümler | Sorulara cevap verdiği nesneler |
|---|---|---|
| Zekeriya | 1, 2, istisna (a), demo 1–3 ve R1, fatura onayı, Flask sipariş/stok, kapanış | trg_siparis_onay, trg_siparis_onay_risk, trg_rezervasyon_bakiye, trg_belge_toplam, trg_fatura_onay_cari, trg_odeme_cari, sp_tekliften_siparis_olustur, sp_stok_hareketi_yaz, cari_app yetkileri |
| Yoldaş | istisna (c), demo 5 ve 7, Flask ürün ekranı | trg_transfer_*, trg_sayim_onay, sp_irsaliyelerden_fatura_kes, sp_odeme_kaydet, vw_ortalama_maliyet, mv_satis_karlilik, fn_efektif_birim_fiyat |
| Buğra | istisna (b) stok ve (d), demo 4, R3 ve 8 | trg_stok_hareket_bakiye, trg_defter_degistirilemez, trg_irsaliye_stok, trg_sevk_uygunluk, trg_audit_log, vw_depo_stok, vw_fefo_envanter |
| Emin | istisna (b) cari, R2 ve R4 | trg_cari_risk_kontrol, trg_odeme_kapatma_kontrol, vw_cari_bakiye, vw_cari_risk_durumu, vw_fatura_odeme_durumu, vw_cari_yaslandirma |

Kimse başkasının nesnesini anlatmaz; soru başkasının nesnesine gelirse "bunu X yazdı" deyip söz verilir.

## Kontrol soruları (Zk-12)

- **İş kurallarını neden uygulamada değil veritabanında tuttuk?** Veriye tek giriş noktası veritabanıdır; Flask, pgAdmin, bir betik veya ileride başka bir uygulama aynı kurala takılır. Kural transaction içinde çalıştığı için yarım iş kalmaz (R1'de onay dahil her şey geri alınır) ve eş zamanlı iki işlem kilitle sıraya girer. Uygulamadaki kontrol yalnızca kullanıcıya erken uyarıdır.
- **3NF'den hangi dört noktada bilinçli ayrıldık?** (a) belge toplamı, (b) stok bakiyesi önbelleği ve değiştirilemez defterler, (c) Irsaliye_Detaylari.varyant_id, (d) Sistem_Loglari JSONB. Hepsini ya yalnızca bir tetikleyici yazar ya da bir kısıt çelişkiyi imkânsız kılar; uygulama rolü bu sütun ve tablolara doğrudan yazamaz (yukarıdaki tablo).
