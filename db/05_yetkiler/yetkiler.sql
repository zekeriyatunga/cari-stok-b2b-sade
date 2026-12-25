-- Yetkiler: uygulama rolü cari_app
-- Modül: M3 Kullanıcı ve yetki (RBAC) | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "Yetkiler (db/05_yetkiler)" bölümü
-- Not: kur.sql'in EN SONUNDA çalışır; kendinden önce kurulan bütün tablo, görünüm ve fonksiyonlara yetki verir.
--
-- Flask postgres süper kullanıcısıyla bağlanmamalı: bir SQL hatası ya da açık bütün veritabanını açar.
-- cari_app giriş yapamayan (NOLOGIN) bir grup roldür; uygulama, bu role üye bir giriş rolüyle bağlanır.
-- Giriş rolü her geliştiricinin kendi makinesinde bir kez açılır (şifre repoya yazılmaz), örnek:
--     CREATE ROLE cari_web LOGIN PASSWORD '<.env dosyasındaki DB_PASSWORD>' IN ROLE cari_app;
-- ve .env içinde DB_USER=cari_web yapılır.
--
-- Kurallar:
--   1) Okuma: bütün tablo ve görünümler okunabilir; yalnızca Kullanicilar.sifre_hash okunamaz
--      (giriş fn_kimlik_dogrula ile SECURITY DEFINER üzerinden yapılır).
--   2) Belgeler (teklif, sipariş, irsaliye, fatura, ödeme, transfer, sayım) eklenip güncellenebilir;
--      genel_toplam sütunu güncellenemez, onu yalnızca trg_belge_toplam yazar (istisna a).
--   3) Defterler ve günlükler doğrudan yazılamaz: Stok_Hareketleri, Stok_Bakiyeleri, Stok_Rezervasyonlari,
--      Cari_Hareketler, Siparis_Durum_Tarihcesi, Urun_Fiyat_Gecmisi, Sistem_Loglari. Bunlara yalnızca
--      SECURITY DEFINER tetikleyiciler ve prosedürler (ör. sp_stok_hareketi_yaz) yazar.
--   4) Referans ve kullanıcı tabloları (para birimi, rol, kullanıcı, depo yapısı ...) salt okunurdur.
--   5) Fonksiyon ve prosedürler varsayılan olarak herkese (PUBLIC) açıktır; bu kapatılır, uygulamanın
--      çağıracağı (tetikleyici olmayan) fonksiyon ve prosedürler yalnızca cari_app'e açılır.

-- Rol kümeye (cluster) aittir, sifirla.sql ile silinmez; varsa yeniden oluşturulmaz
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'cari_app') THEN
        CREATE ROLE cari_app NOLOGIN;
    END IF;
END;
$$;

-- Şemada herkes nesne oluşturamasın; cari_app yalnızca kullanabilsin
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO cari_app;

-- 1) Okuma
GRANT SELECT ON ALL TABLES IN SCHEMA public TO cari_app;  -- görünümler de dahil
REVOKE SELECT ON Kullanicilar FROM cari_app;
DO $$
DECLARE
    v_sutunlar TEXT;
BEGIN
    SELECT string_agg(quote_ident(column_name), ', ' ORDER BY ordinal_position) INTO v_sutunlar
      FROM information_schema.columns
     WHERE table_schema = 'public' AND table_name = 'kullanicilar' AND column_name <> 'sifre_hash';
    EXECUTE format('GRANT SELECT (%s) ON Kullanicilar TO cari_app', v_sutunlar);
END;
$$;

-- 2) Belgeler: ekleme ve güncelleme (genel_toplam hariç), kalemlerde silme
DO $$
DECLARE
    v_tablo TEXT;
    v_sutunlar TEXT;
BEGIN
    FOREACH v_tablo IN ARRAY ARRAY[
        'teklifler', 'teklif_detaylari', 'siparisler', 'siparis_detaylari',
        'sevkiyatlar', 'irsaliyeler', 'irsaliye_detaylari',
        'faturalar', 'fatura_detaylari', 'odemeler', 'odeme_kapatmalari', 'cek_senetler',
        'depo_transferleri', 'transfer_detaylari', 'stok_sayimlari', 'stok_sayim_detaylari',
        -- ürün ekranı ve mal kabulde açılan lot
        'urunler', 'urun_varyantlari', 'musteri_ozel_fiyatlar', 'parti_lotlar']
    LOOP
        SELECT string_agg(quote_ident(column_name), ', ' ORDER BY ordinal_position) INTO v_sutunlar
          FROM information_schema.columns
         WHERE table_schema = 'public' AND table_name = v_tablo
           AND column_name <> 'genel_toplam'
           AND is_generated = 'NEVER';
        EXECUTE format('GRANT INSERT ON %I TO cari_app', v_tablo);
        EXECUTE format('GRANT UPDATE (%s) ON %I TO cari_app', v_sutunlar, v_tablo);
    END LOOP;
END;
$$;
GRANT DELETE ON Teklif_Detaylari, Siparis_Detaylari, Fatura_Detaylari, Odeme_Kapatmalari TO cari_app;

-- Kimlik (SERIAL) sütunlarının sayaçları: INSERT için nextval gerekir
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO cari_app;

-- 5) Fonksiyon ve prosedürler
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL PROCEDURES IN SCHEMA public FROM PUBLIC;
DO $$
DECLARE
    v_rutin REGPROCEDURE;
BEGIN
    -- Tetikleyici fonksiyonları doğrudan çağrılamaz, yetki gerekmez; uzantı (pgcrypto, btree_gist) fonksiyonlarına dokunulmaz
    FOR v_rutin IN
        SELECT p.oid::REGPROCEDURE
          FROM pg_proc p
         WHERE p.pronamespace = 'public'::REGNAMESPACE
           AND p.prorettype <> 'trigger'::REGTYPE
           AND NOT EXISTS (SELECT 1 FROM pg_depend d
                            WHERE d.classid = 'pg_proc'::REGCLASS AND d.objid = p.oid AND d.deptype = 'e')
    LOOP
        EXECUTE format('GRANT EXECUTE ON ROUTINE %s TO cari_app', v_rutin);
    END LOOP;
END;
$$;
