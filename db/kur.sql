-- Tüm tabloları numara sırasıyla oluşturur (numara = FK sırası).
-- Çalıştırma: repo kökünden  psql -d cari_stok -f db/kur.sql   (Windows: -U postgres ekle)
-- Gereksinim: PostgreSQL 15 veya üstü.

\encoding UTF8
\set ON_ERROR_STOP on

CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pgcrypto;  -- şifre doğrulama (fn_kimlik_dogrula)

\i db/01_tablolar/01_para_birimleri.sql
\i db/01_tablolar/02_doviz_kurlari.sql
\i db/01_tablolar/03_ulkeler.sql
\i db/01_tablolar/04_iller.sql
\i db/01_tablolar/05_ilceler.sql
\i db/01_tablolar/06_bankalar.sql
\i db/01_tablolar/07_vergi_daireleri.sql
\i db/01_tablolar/10_isletmeler.sql
\i db/01_tablolar/12_adresler.sql
\i db/01_tablolar/13_isletme_subeleri.sql
\i db/01_tablolar/15_roller.sql
\i db/01_tablolar/18_kullanicilar.sql
\i db/01_tablolar/19_kullanici_rolleri.sql
\i db/01_tablolar/20_kategoriler.sql
\i db/01_tablolar/21_markalar.sql
\i db/01_tablolar/22_birimler.sql
\i db/01_tablolar/23_vergi_tanimlari.sql
\i db/01_tablolar/24_vergi_oran_donemleri.sql
\i db/01_tablolar/25_urunler.sql
\i db/01_tablolar/26_urun_birim_donusumleri.sql
\i db/01_tablolar/28_urun_varyantlari.sql
\i db/01_tablolar/32_urun_fiyat_gecmisi.sql
\i db/01_tablolar/36_musteri_ozel_fiyatlar.sql
\i db/01_tablolar/39_depolar.sql
\i db/01_tablolar/40_depo_bolgeleri.sql
\i db/01_tablolar/41_depo_lokasyonlari.sql
\i db/01_tablolar/43_hareket_tipleri.sql
\i db/01_tablolar/44_parti_lotlar.sql
\i db/01_tablolar/47_stok_bakiyeleri.sql
\i db/01_tablolar/51_teklifler.sql
\i db/01_tablolar/52_teklif_detaylari.sql
\i db/01_tablolar/55_siparis_durumlari.sql
\i db/01_tablolar/56_siparisler.sql
\i db/01_tablolar/57_siparis_detaylari.sql
\i db/01_tablolar/58_siparis_durum_tarihcesi.sql
\i db/01_tablolar/60_stok_rezervasyonlari.sql
\i db/01_tablolar/63_sevkiyatlar.sql
\i db/01_tablolar/64_irsaliyeler.sql
\i db/01_tablolar/65_irsaliye_detaylari.sql
\i db/01_tablolar/74_depo_transferleri.sql
\i db/01_tablolar/75_transfer_detaylari.sql
\i db/01_tablolar/76_stok_sayimlari.sql
\i db/01_tablolar/77_stok_sayim_detaylari.sql
\i db/01_tablolar/78_stok_hareketleri.sql
\i db/01_tablolar/79_faturalar.sql
\i db/01_tablolar/80_fatura_detaylari.sql
\i db/01_tablolar/84_odeme_yontemleri.sql
\i db/01_tablolar/85_banka_hesaplari.sql
\i db/01_tablolar/86_kasalar.sql
\i db/01_tablolar/87_cek_senetler.sql
\i db/01_tablolar/88_odemeler.sql
\i db/01_tablolar/90_odeme_kapatmalari.sql
\i db/01_tablolar/92_cari_hareketler.sql
\i db/01_tablolar/93_cari_risk_limitleri.sql
\i db/01_tablolar/95_sistem_loglari.sql

-- Fonksiyonlar ve tetikleyiciler (tablolardan sonra)
\i db/04_fonksiyon_trigger/fn_kimlik_dogrula.sql
\i db/04_fonksiyon_trigger/trg_belge_toplam.sql
\i db/04_fonksiyon_trigger/trg_siparis_durum_tarihce.sql
\i db/04_fonksiyon_trigger/trg_rezervasyon_bakiye.sql
\i db/04_fonksiyon_trigger/trg_fatura_onay_cari.sql
\i db/04_fonksiyon_trigger/trg_odeme_cari.sql
\i db/04_fonksiyon_trigger/sp_tekliften_siparis_olustur.sql
\i db/04_fonksiyon_trigger/fn_birim_cevir.sql
\i db/04_fonksiyon_trigger/fn_gecerli_vergi_orani.sql
\i db/04_fonksiyon_trigger/fn_efektif_birim_fiyat.sql
\i db/04_fonksiyon_trigger/sp_irsaliyelerden_fatura_kes.sql
\i db/04_fonksiyon_trigger/sp_stok_hareketi_yaz.sql
\i db/03_view/vw_siparis_sevk_durumu.sql
\i db/04_fonksiyon_trigger/trg_kategori_dongu_engel.sql
\i db/04_fonksiyon_trigger/trg_fiyat_gecmisi.sql
\i db/04_fonksiyon_trigger/trg_transfer_kontrol.sql
\i db/04_fonksiyon_trigger/trg_transfer_hareket.sql
\i db/04_fonksiyon_trigger/trg_sayim_onay.sql
\i db/04_fonksiyon_trigger/trg_odeme_kontrol.sql
\i db/04_fonksiyon_trigger/trg_odeme_kapatma_kontrol.sql
\i db/04_fonksiyon_trigger/sp_odeme_kaydet.sql

\i db/03_view/vw_cari_bakiye.sql
\i db/03_view/vw_cari_risk_durumu.sql
\i db/04_fonksiyon_trigger/trg_cari_risk_kontrol.sql

\i db/03_view/vw_fatura_odeme_durumu.sql
\i db/03_view/vw_kasa_banka_bakiye.sql
\i db/03_view/vw_cek_senet_portfoy.sql
\i db/03_view/vw_cari_yaslandirma.sql
\i db/03_view/vw_transfer_fire.sql
\i db/03_view/vw_ortalama_maliyet.sql
\i db/03_view/mv_satis_karlilik.sql

-- Buğra (Tur 5): stok hareket/bakiye, defter koruma, irsaliye/sevk, denetim ve görünümler
\i db/04_fonksiyon_trigger/trg_stok_hareket_bakiye.sql
\i db/04_fonksiyon_trigger/trg_defter_degistirilemez.sql
\i db/04_fonksiyon_trigger/trg_sevk_uygunluk.sql
\i db/04_fonksiyon_trigger/trg_irsaliye_stok.sql
\i db/04_fonksiyon_trigger/trg_audit_log.sql
\i db/03_view/vw_depo_stok.sql
\i db/03_view/vw_fefo_envanter.sql
\i db/04_fonksiyon_trigger/trg_siparis_onay.sql

-- Yetkiler (EN SONDA kalmalı: kendinden önce kurulan bütün nesnelere yetki verir)
\i db/05_yetkiler/yetkiler.sql
