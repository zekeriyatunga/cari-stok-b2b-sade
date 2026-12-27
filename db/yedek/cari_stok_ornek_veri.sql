-- Örnek veriyle dolu veritabanı yedeği (Tur 6 · Zk-11)
-- Üretim: temiz kurulum (db/kur.sql) + db/ornek_veri_yukle.sql + REFRESH MATERIALIZED VIEW mv_satis_karlilik,
--         ardından pg_dump --no-owner --no-privileges (PostgreSQL 18.6).
-- PostgreSQL 15 ile uyum için pg_dump'ın 17+/18'e özgü üç satırı (\restrict, \unrestrict, SET transaction_timeout) çıkarıldı.
-- Geri yükleme (boş, UTF8 bir veritabanına):
--     psql -U postgres -d cari_stok_yedek -v ON_ERROR_STOP=1 -f db/yedek/cari_stok_ornek_veri.sql
--     psql -U postgres -d cari_stok_yedek -f db/05_yetkiler/yetkiler.sql      (cari_app yetkileri yedekte yoktur)
-- Şema veya örnek veri değişirse bu dosya güncel kalmaz; asıl kaynak db/kur.sql ve db/02_ornek_veri/'dir.

--
-- PostgreSQL database dump
--


-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: fn_audit_log(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_audit_log() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
    v_eski JSONB;
    v_yeni JSONB;
    v_kayit_id BIGINT;
BEGIN
    v_eski := to_jsonb(OLD);
    IF TG_OP = 'UPDATE' THEN
        v_yeni := to_jsonb(NEW);
    ELSE
        v_yeni := NULL;
    END IF;

    v_kayit_id := (COALESCE(v_yeni, v_eski) ->> TG_ARGV[0])::BIGINT;

    INSERT INTO Sistem_Loglari (kullanici_id, tablo_adi, kayit_id, islem, eski_veri, yeni_veri)
    VALUES (v_kullanici_id, TG_TABLE_NAME, v_kayit_id, TG_OP, v_eski, v_yeni);

    RETURN NULL;
END;
$$;


--
-- Name: fn_belge_toplam(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_belge_toplam() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_baslik_id INT;
    v_basliklar INT[];
BEGIN
    -- Kalem bir belgeden diğerine taşınırsa (UPDATE) iki başlık da yeniden hesaplanır
    IF TG_TABLE_NAME = 'teklif_detaylari' THEN
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.teklif_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.teklif_id; END IF;
    ELSIF TG_TABLE_NAME = 'siparis_detaylari' THEN
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.siparis_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.siparis_id; END IF;
    ELSE
        IF TG_OP <> 'INSERT' THEN v_basliklar := v_basliklar || OLD.fatura_id; END IF;
        IF TG_OP <> 'DELETE' THEN v_basliklar := v_basliklar || NEW.fatura_id; END IF;
    END IF;

    -- Küçük kimlikten büyüğe gidilir; iki oturum başlıkları ters sırada kilitleyip birbirini bekletmesin
    FOR v_baslik_id IN SELECT DISTINCT b FROM unnest(v_basliklar) AS b ORDER BY b LOOP
        -- Önce başlık kilitlenir: aynı belgeye aynı anda kalem ekleyen ikinci oturum burada bekler,
        -- kilit açılınca birincinin kalemini de görerek toplar.
        IF TG_TABLE_NAME = 'teklif_detaylari' THEN
            PERFORM 1 FROM Teklifler WHERE teklif_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Teklifler
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100), 2)), 0)
                         FROM Teklif_Detaylari d
                        WHERE d.teklif_id = v_baslik_id)
             WHERE teklif_id = v_baslik_id;
        ELSIF TG_TABLE_NAME = 'siparis_detaylari' THEN
            PERFORM 1 FROM Siparisler WHERE siparis_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Siparisler
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100), 2)), 0)
                         FROM Siparis_Detaylari d
                        WHERE d.siparis_id = v_baslik_id)
             WHERE siparis_id = v_baslik_id;
        ELSE
            PERFORM 1 FROM Faturalar WHERE fatura_id = v_baslik_id FOR NO KEY UPDATE;

            UPDATE Faturalar
               SET genel_toplam = (
                       SELECT COALESCE(SUM(round(d.miktar * d.birim_fiyat
                                                 * (1 - d.iskonto_orani / 100)
                                                 * (1 + d.kdv_orani / 100 * (1 - d.tevkifat_orani / 100)), 2)), 0)
                         FROM Fatura_Detaylari d
                        WHERE d.fatura_id = v_baslik_id)
             WHERE fatura_id = v_baslik_id;
        END IF;
    END LOOP;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;


--
-- Name: fn_birim_cevir(integer, integer, numeric); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_birim_cevir(p_urun_id integer, p_birim_id integer, p_miktar numeric) RETURNS numeric
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    v_temel_birim_id SMALLINT;
    v_carpan NUMERIC(12,4);
BEGIN
    SELECT temel_birim_id INTO v_temel_birim_id
      FROM Urunler
     WHERE urun_id = p_urun_id;

    IF v_temel_birim_id IS NULL THEN
        RAISE EXCEPTION 'Ürün bulunamadı (urun_id=%)', p_urun_id;
    END IF;

    IF p_birim_id = v_temel_birim_id THEN
        RETURN p_miktar;
    END IF;

    SELECT carpan INTO v_carpan
      FROM Urun_Birim_Donusumleri
     WHERE urun_id = p_urun_id
       AND birim_id = p_birim_id;

    IF v_carpan IS NULL THEN
        RAISE EXCEPTION 'Ürün % için birim % dönüşümü tanımlı değil', p_urun_id, p_birim_id;
    END IF;

    RETURN p_miktar * v_carpan;
END;
$$;


--
-- Name: fn_cari_risk_kontrol(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_cari_risk_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_stok_rezerve   BOOLEAN;
    v_toplam_limit   NUMERIC(16,2);
    v_engelle_mi     BOOLEAN;
    v_mevcut_bakiye  NUMERIC(15,2);
    v_yeni_bakiye    NUMERIC(15,2);
BEGIN
    -- Sipariş durumunun stok rezerve edip etmediğini kontrol et
    SELECT stok_rezerve_eder_mi
      INTO v_stok_rezerve
      FROM Siparis_Durumlari
     WHERE durum_id = NEW.durum_id;

    IF NOT COALESCE(v_stok_rezerve, FALSE) THEN
        RETURN NEW;
    END IF;

    -- İlgili satıcı (alacaklı) - alıcı (borçlu) çifti için risk limitini al
    SELECT toplam_limit, siparis_engelle_mi
      INTO v_toplam_limit, v_engelle_mi
      FROM Cari_Risk_Limitleri
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id   = NEW.alici_isletme_id
       AND para_birimi_id      = NEW.para_birimi_id;

    -- Limit tanımlı değilse izin ver
    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    -- Güncel cari bakiyeyi al (hareket yoksa 0)
    SELECT COALESCE(bakiye, 0.00)
      INTO v_mevcut_bakiye
      FROM vw_cari_bakiye
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id   = NEW.alici_isletme_id
       AND para_birimi_id      = NEW.para_birimi_id;

    v_mevcut_bakiye := COALESCE(v_mevcut_bakiye, 0.00);
    v_yeni_bakiye   := v_mevcut_bakiye + COALESCE(NEW.genel_toplam, 0.00);

    IF v_yeni_bakiye > v_toplam_limit THEN
        IF COALESCE(v_engelle_mi, FALSE) THEN
            RAISE EXCEPTION 'Cari risk limiti aşıldı: Mevcut bakiye (%) + sipariş tutarı (%) = %, toplam limit = %.',
                v_mevcut_bakiye, COALESCE(NEW.genel_toplam, 0.00), v_yeni_bakiye, v_toplam_limit;
        ELSE
            RAISE NOTICE 'Uyarı: Cari risk limiti aşıldı (engelleme kapalı). Mevcut bakiye (%) + sipariş tutarı (%) = %, toplam limit = %.',
                v_mevcut_bakiye, COALESCE(NEW.genel_toplam, 0.00), v_yeni_bakiye, v_toplam_limit;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_defter_degistirilemez(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_defter_degistirilemez() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION '% tablosunda % işlemi yasaktır. Defter kayıtları değiştirilemez; düzeltme ters kayıtla yapılır.',
        TG_TABLE_NAME, TG_OP;
END;
$$;


--
-- Name: fn_efektif_birim_fiyat(integer, integer, integer, integer, numeric, date); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_efektif_birim_fiyat(p_satici_id integer, p_alici_id integer, p_varyant_id integer, p_birim_id integer, p_miktar numeric, p_tarih date DEFAULT CURRENT_DATE) RETURNS numeric
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    v_fiyat NUMERIC(15,2);
    v_urun_id INT;
    v_temel_birim_id SMALLINT;
BEGIN
    SELECT ozel_fiyat INTO v_fiyat
      FROM Musteri_Ozel_Fiyatlar
     WHERE satici_isletme_id = p_satici_id
       AND alici_isletme_id = p_alici_id
       AND varyant_id = p_varyant_id
       AND birim_id = p_birim_id
       AND baslangic <= p_tarih
       AND (bitis IS NULL OR bitis >= p_tarih);

    IF v_fiyat IS NOT NULL THEN
        RETURN v_fiyat;
    END IF;

    SELECT liste_fiyati, urun_id INTO v_fiyat, v_urun_id
      FROM Urun_Varyantlari
     WHERE varyant_id = p_varyant_id;

    IF v_fiyat IS NULL THEN
        RAISE EXCEPTION 'Varyant bulunamadı (varyant_id=%)', p_varyant_id;
    END IF;

    SELECT temel_birim_id INTO v_temel_birim_id
      FROM Urunler
     WHERE urun_id = v_urun_id;

    IF p_birim_id <> v_temel_birim_id THEN
        RETURN round(
            fn_efektif_birim_fiyat(p_satici_id, p_alici_id, p_varyant_id, v_temel_birim_id,
                                   fn_birim_cevir(v_urun_id, p_birim_id, p_miktar), p_tarih)
            * fn_birim_cevir(v_urun_id, p_birim_id, 1), 2);
    END IF;

    RETURN v_fiyat;
END;
$$;


--
-- Name: fn_fatura_onay_cari(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_fatura_onay_cari() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_alacakli_id INT;
    v_borclu_id INT;
    v_iade BOOLEAN := (NEW.fatura_tipi = 'IADE');
BEGIN
    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum = 'ONAYLANDI' AND NEW.durum = 'TASLAK' THEN
        RAISE EXCEPTION 'Onaylanmış fatura (%) taslağa döndürülemez; iptal edilip yeniden kesilmelidir', NEW.fatura_no;
    END IF;
    IF OLD.durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İptal edilmiş fatura (%) yeniden açılamaz', NEW.fatura_no;
    END IF;

    -- Cari çift her zaman satıcı (alacaklı) - alıcı (borçlu) yönündedir
    IF v_iade THEN
        v_alacakli_id := NEW.alici_isletme_id;
        v_borclu_id := NEW.duzenleyen_isletme_id;
    ELSE
        v_alacakli_id := NEW.duzenleyen_isletme_id;
        v_borclu_id := NEW.alici_isletme_id;
    END IF;

    IF NEW.durum = 'ONAYLANDI' THEN
        IF NEW.genel_toplam <= 0 THEN
            RAISE EXCEPTION 'Fatura (%) onaylanamadı: kalemi yok ya da toplamı sıfır', NEW.fatura_no;
        END IF;

        INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi,
                                     para_birimi_id, borc_tutari, alacak_tutari, kur_degeri, vade_tarihi)
        VALUES (v_alacakli_id, v_borclu_id, NEW.fatura_id, FALSE, NEW.para_birimi_id,
                CASE WHEN v_iade THEN 0 ELSE NEW.genel_toplam END,
                CASE WHEN v_iade THEN NEW.genel_toplam ELSE 0 END,
                NEW.kur_degeri, NEW.vade_tarihi);

    ELSIF NEW.durum = 'IPTAL' AND OLD.durum = 'ONAYLANDI' THEN
        -- Ters kayıt, onaydaki kaydın tutarını aynen geri alır (fatura sonradan değişmiş olsa bile)
        INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, fatura_id, ters_kayit_mi,
                                     para_birimi_id, borc_tutari, alacak_tutari, kur_degeri, vade_tarihi)
        SELECT alacakli_isletme_id, borclu_isletme_id, fatura_id, TRUE,
               para_birimi_id, alacak_tutari, borc_tutari, kur_degeri, vade_tarihi
          FROM Cari_Hareketler
         WHERE fatura_id = NEW.fatura_id
           AND NOT ters_kayit_mi;
    END IF;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;


--
-- Name: fn_fiyat_gecmisi(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_fiyat_gecmisi() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    IF NEW.liste_fiyati IS DISTINCT FROM OLD.liste_fiyati THEN
        INSERT INTO Urun_Fiyat_Gecmisi (varyant_id, eski_fiyat, yeni_fiyat, degistiren_id)
        VALUES (NEW.varyant_id, OLD.liste_fiyati, NEW.liste_fiyati,
                NULLIF(current_setting('app.kullanici_id', true), '')::INT);
    END IF;
    RETURN NULL;
END;
$$;


--
-- Name: fn_gecerli_vergi_orani(integer, date); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_gecerli_vergi_orani(p_vergi_id integer, p_tarih date DEFAULT CURRENT_DATE) RETURNS numeric
    LANGUAGE sql STABLE
    AS $$
    SELECT oran_yuzde
      FROM Vergi_Oran_Donemleri
     WHERE vergi_id = p_vergi_id
       AND baslangic <= p_tarih
       AND (bitis IS NULL OR bitis >= p_tarih)
     LIMIT 1;
$$;


--
-- Name: fn_irsaliye_stok(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_irsaliye_stok() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_irsaliye_tipi VARCHAR(5);
    v_hareket_kodu VARCHAR(20);
    v_hareket_tipi_id SMALLINT;
    v_kullanici_id INT;
BEGIN
    SELECT irsaliye_tipi INTO v_irsaliye_tipi
      FROM Irsaliyeler
     WHERE irsaliye_id = NEW.irsaliye_id;

    IF TG_OP = 'INSERT' AND NEW.kaynak_lokasyon_id IS NOT NULL THEN
        v_kullanici_id := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
        IF v_kullanici_id IS NULL THEN
            RAISE EXCEPTION 'İrsaliye stok çıkışı yazılamadı: app.kullanici_id ayarlanmamış'
                USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
        END IF;

        -- Tüm rezerve stok sevk edilirken fiziksel < rezerve hatasını önlemek için önce rezervasyonu kapat
        IF NEW.siparis_detay_id IS NOT NULL AND v_irsaliye_tipi = 'SEVK' THEN
            UPDATE Stok_Rezervasyonlari
               SET durum = 'SEVK'
             WHERE siparis_detay_id = NEW.siparis_detay_id
               AND lokasyon_id = NEW.kaynak_lokasyon_id
               AND lot_id IS NOT DISTINCT FROM NEW.lot_id
               AND durum = 'AKTIF';
        END IF;

        v_hareket_kodu := CASE WHEN v_irsaliye_tipi = 'SEVK' THEN 'SATIS_CIKIS' ELSE 'IADE_CIKIS' END;
        SELECT hareket_tipi_id INTO v_hareket_tipi_id
          FROM Hareket_Tipleri
         WHERE kod = v_hareket_kodu;

        INSERT INTO Stok_Hareketleri (
            hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
            irsaliye_detay_id, kullanici_id
        )
        VALUES (
            v_hareket_tipi_id, NEW.varyant_id, NEW.kaynak_lokasyon_id, NEW.lot_id, NEW.miktar,
            NEW.irsaliye_detay_id, v_kullanici_id
        );
    END IF;

    IF TG_OP = 'UPDATE'
       AND OLD.teslim_alinan_miktar IS NULL
       AND NEW.teslim_alinan_miktar IS NOT NULL
       AND NEW.teslim_alinan_miktar > 0
       AND NEW.hedef_lokasyon_id IS NOT NULL THEN

        v_kullanici_id := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
        IF v_kullanici_id IS NULL THEN
            RAISE EXCEPTION 'İrsaliye mal kabul girişi yazılamadı: app.kullanici_id ayarlanmamış'
                USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
        END IF;

        v_hareket_kodu := CASE WHEN v_irsaliye_tipi = 'SEVK' THEN 'ALIS_GIRIS' ELSE 'IADE_GIRIS' END;
        SELECT hareket_tipi_id INTO v_hareket_tipi_id
          FROM Hareket_Tipleri
         WHERE kod = v_hareket_kodu;

        INSERT INTO Stok_Hareketleri (
            hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
            irsaliye_detay_id, kullanici_id
        )
        VALUES (
            v_hareket_tipi_id, NEW.varyant_id, NEW.hedef_lokasyon_id, NEW.lot_id, NEW.teslim_alinan_miktar,
            NEW.irsaliye_detay_id, v_kullanici_id
        );
    END IF;

    RETURN NULL;
END;
$$;


--
-- Name: fn_kategori_dongu_engel(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_kategori_dongu_engel() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_dongu_var BOOLEAN;
BEGIN
    IF NEW.ust_kategori_id IS NULL THEN
        RETURN NEW;
    END IF;

    WITH RECURSIVE ust_zincir AS (
        SELECT kategori_id, ust_kategori_id
          FROM Kategoriler
         WHERE kategori_id = NEW.ust_kategori_id
        UNION
        SELECT k.kategori_id, k.ust_kategori_id
          FROM Kategoriler k
          JOIN ust_zincir z ON k.kategori_id = z.ust_kategori_id
    )
    SELECT EXISTS (SELECT 1 FROM ust_zincir WHERE NEW.kategori_id IN (kategori_id, ust_kategori_id)) INTO v_dongu_var;

    IF v_dongu_var THEN
        RAISE EXCEPTION 'Kategori döngüsü: % kategorisi kendi alt dalındaki bir kategoriye (kategori_id=%) bağlanamaz',
            NEW.kod, NEW.ust_kategori_id
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_kimlik_dogrula(character varying, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_kimlik_dogrula(p_kullanici_adi character varying, p_sifre text) RETURNS TABLE(kullanici_id integer, isletme_id integer, ad character varying, soyad character varying, roller character varying[])
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
    UPDATE Kullanicilar k
       SET son_giris = now()
     WHERE k.kullanici_adi = p_kullanici_adi
       AND k.aktif_mi
       -- crypt, kayıtlı hash'in içindeki tuzu kullanır; şifre doğruysa aynı hash çıkar
       AND k.sifre_hash = crypt(p_sifre, k.sifre_hash)
    RETURNING
        k.kullanici_id,
        k.isletme_id,
        k.ad,
        k.soyad,
        ARRAY(
            SELECT r.kod
              FROM Kullanici_Rolleri kr
              JOIN Roller r ON r.rol_id = kr.rol_id
             WHERE kr.kullanici_id = k.kullanici_id
             ORDER BY r.kod
        );
$$;


--
-- Name: fn_odeme_cari(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_odeme_cari() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.durum = 'ONAYLANDI' THEN
            INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, odeme_id, ters_kayit_mi,
                                         para_birimi_id, borc_tutari, alacak_tutari, kur_degeri)
            VALUES (NEW.alan_isletme_id, NEW.odeyen_isletme_id, NEW.odeme_id, FALSE,
                    NEW.para_birimi_id, 0, NEW.tutar, NEW.kur_degeri);
        END IF;
        RETURN NULL;
    END IF;

    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İptal edilmiş ödeme (%) yeniden onaylanamaz; yeni ödeme girilmelidir', NEW.odeme_no;
    END IF;

    -- ONAYLANDI -> IPTAL: onaydaki kaydın tutarı aynen geri alınır
    INSERT INTO Cari_Hareketler (alacakli_isletme_id, borclu_isletme_id, odeme_id, ters_kayit_mi,
                                 para_birimi_id, borc_tutari, alacak_tutari, kur_degeri)
    SELECT alacakli_isletme_id, borclu_isletme_id, odeme_id, TRUE,
           para_birimi_id, alacak_tutari, borc_tutari, kur_degeri
      FROM Cari_Hareketler
     WHERE odeme_id = NEW.odeme_id
       AND NOT ters_kayit_mi;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;


--
-- Name: fn_odeme_kapatma_kontrol(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_odeme_kapatma_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_odeme_tutar       NUMERIC(15,2);
    v_odeme_durum       VARCHAR(20);
    v_odeyen_isletme    INT;
    v_alan_isletme      INT;
    v_fatura_toplam     NUMERIC(15,2);
    v_fatura_duzenleyen INT;
    v_fatura_alici      INT;
    v_mevcut_odeme_top  NUMERIC(15,2);
    v_mevcut_fatura_top NUMERIC(15,2);
BEGIN
    -- Ödeme bilgilerini al
    SELECT tutar, durum, odeyen_isletme_id, alan_isletme_id
      INTO v_odeme_tutar, v_odeme_durum, v_odeyen_isletme, v_alan_isletme
      FROM Odemeler
     WHERE odeme_id = NEW.odeme_id;

    -- İptal edilmiş ödeme ile kapatma yapılmasını engelle
    IF v_odeme_durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İptal edilmiş ödeme (%) ile fatura kapatılamaz.', NEW.odeme_id;
    END IF;

    -- Fatura bilgilerini al
    SELECT genel_toplam, duzenleyen_isletme_id, alici_isletme_id
      INTO v_fatura_toplam, v_fatura_duzenleyen, v_fatura_alici
      FROM Faturalar
     WHERE fatura_id = NEW.fatura_id;

    -- 1) Taraf uyumu kontrolü: ödemeyi yapan faturanın alıcısı, alan faturanın düzenleyeni olmalı
    IF v_odeyen_isletme <> v_fatura_alici OR v_alan_isletme <> v_fatura_duzenleyen THEN
        RAISE EXCEPTION 'Taraf uyumsuzluğu: Ödeyen (%) fatura alıcısı (%) ve alan (%) fatura düzenleyeni (%) olmalıdır.',
            v_odeyen_isletme, v_fatura_alici, v_alan_isletme, v_fatura_duzenleyen;
    END IF;

    -- 2) Bu ödemenin mevcut kapatma toplamını bul (UPDATE ise eski satırı çıkar)
    SELECT COALESCE(SUM(ok.tutar), 0)
      INTO v_mevcut_odeme_top
      FROM Odeme_Kapatmalari ok
      JOIN Odemeler o ON o.odeme_id = ok.odeme_id
     WHERE ok.odeme_id = NEW.odeme_id
       AND o.durum <> 'IPTAL'
       AND NOT (TG_OP = 'UPDATE' AND ok.odeme_id = OLD.odeme_id AND ok.fatura_id = OLD.fatura_id);

    IF (v_mevcut_odeme_top + NEW.tutar) > v_odeme_tutar THEN
        RAISE EXCEPTION 'Ödeme tutarı aşıldı: Kapatma toplamı (%) ödeme tutarını (%) geçemez.',
            (v_mevcut_odeme_top + NEW.tutar), v_odeme_tutar;
    END IF;

    -- 3) Bu faturanın mevcut kapatma toplamını bul (iptal ödemeler hariç, UPDATE ise eski satırı çıkar)
    SELECT COALESCE(SUM(ok.tutar), 0)
      INTO v_mevcut_fatura_top
      FROM Odeme_Kapatmalari ok
      JOIN Odemeler o ON o.odeme_id = ok.odeme_id
     WHERE ok.fatura_id = NEW.fatura_id
       AND o.durum <> 'IPTAL'
       AND NOT (TG_OP = 'UPDATE' AND ok.odeme_id = OLD.odeme_id AND ok.fatura_id = OLD.fatura_id);

    IF (v_mevcut_fatura_top + NEW.tutar) > v_fatura_toplam THEN
        RAISE EXCEPTION 'Fatura tutarı aşıldı: Kapatma toplamı (%) fatura genel toplamını (%) geçemez.',
            (v_mevcut_fatura_top + NEW.tutar), v_fatura_toplam;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_odeme_kontrol(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_odeme_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_yontem_kod VARCHAR(20);
    v_cek_gerekir BOOLEAN;
    v_isletme_id INT;
    v_para_birimi_id SMALLINT;
BEGIN
    -- a) Yöntem ile çek/senet bağlantısı
    SELECT kod, cek_senet_gerektirir_mi INTO v_yontem_kod, v_cek_gerekir
      FROM Odeme_Yontemleri
     WHERE yontem_id = NEW.yontem_id;

    IF v_cek_gerekir AND NEW.cek_senet_id IS NULL THEN
        RAISE EXCEPTION '% yöntemiyle yapılan ödemede cek_senet_id boş olamaz', v_yontem_kod;
    ELSIF NOT v_cek_gerekir AND NEW.cek_senet_id IS NOT NULL THEN
        RAISE EXCEPTION '% yöntemi çek/senet almaz, cek_senet_id boş olmalı', v_yontem_kod;
    END IF;

    -- b) ve c) Ödeyen kasa
    IF NEW.odeyen_kasa_id IS NOT NULL THEN
        SELECT s.isletme_id, k.para_birimi_id INTO v_isletme_id, v_para_birimi_id
          FROM Kasalar k
          JOIN Isletme_Subeleri s ON s.sube_id = k.sube_id
         WHERE k.kasa_id = NEW.odeyen_kasa_id;

        IF v_isletme_id <> NEW.odeyen_isletme_id THEN
            RAISE EXCEPTION 'Ödeyen kasası (kasa_id=%) ödeyen işletmeye (isletme_id=%) ait değil',
                NEW.odeyen_kasa_id, NEW.odeyen_isletme_id;
        END IF;
        IF v_para_birimi_id <> NEW.para_birimi_id THEN
            RAISE EXCEPTION 'Ödeyen kasasının (kasa_id=%) para birimi ödemenin para birimiyle aynı değil',
                NEW.odeyen_kasa_id;
        END IF;
    END IF;

    -- b) ve c) Alan kasa
    IF NEW.alan_kasa_id IS NOT NULL THEN
        SELECT s.isletme_id, k.para_birimi_id INTO v_isletme_id, v_para_birimi_id
          FROM Kasalar k
          JOIN Isletme_Subeleri s ON s.sube_id = k.sube_id
         WHERE k.kasa_id = NEW.alan_kasa_id;

        IF v_isletme_id <> NEW.alan_isletme_id THEN
            RAISE EXCEPTION 'Alan kasası (kasa_id=%) alan işletmeye (isletme_id=%) ait değil',
                NEW.alan_kasa_id, NEW.alan_isletme_id;
        END IF;
        IF v_para_birimi_id <> NEW.para_birimi_id THEN
            RAISE EXCEPTION 'Alan kasasının (kasa_id=%) para birimi ödemenin para birimiyle aynı değil',
                NEW.alan_kasa_id;
        END IF;
    END IF;

    -- c) Banka hesaplarının para birimi (sahipliği bileşik FK denetler)
    IF NEW.odeyen_banka_hesap_id IS NOT NULL THEN
        SELECT para_birimi_id INTO v_para_birimi_id
          FROM Banka_Hesaplari
         WHERE banka_hesap_id = NEW.odeyen_banka_hesap_id;

        IF v_para_birimi_id <> NEW.para_birimi_id THEN
            RAISE EXCEPTION 'Ödeyen banka hesabının (banka_hesap_id=%) para birimi ödemenin para birimiyle aynı değil',
                NEW.odeyen_banka_hesap_id;
        END IF;
    END IF;

    IF NEW.alan_banka_hesap_id IS NOT NULL THEN
        SELECT para_birimi_id INTO v_para_birimi_id
          FROM Banka_Hesaplari
         WHERE banka_hesap_id = NEW.alan_banka_hesap_id;

        IF v_para_birimi_id <> NEW.para_birimi_id THEN
            RAISE EXCEPTION 'Alan banka hesabının (banka_hesap_id=%) para birimi ödemenin para birimiyle aynı değil',
                NEW.alan_banka_hesap_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_rezervasyon_bakiye(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_rezervasyon_bakiye() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    -- Eski anahtarın toplamı (silme, ya da lokasyon/lot/kalem değişimi)
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        PERFORM fn_rezervasyon_bakiye_yaz(OLD.siparis_detay_id, OLD.lokasyon_id, OLD.lot_id, FALSE);
    END IF;

    -- Yeni anahtarın toplamı; AKTIF bir rezervasyon için bakiye satırı bulunmak zorunda
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        PERFORM fn_rezervasyon_bakiye_yaz(NEW.siparis_detay_id, NEW.lokasyon_id, NEW.lot_id,
                                         NEW.durum = 'AKTIF');
    END IF;

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;


--
-- Name: fn_rezervasyon_bakiye_yaz(integer, integer, integer, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_rezervasyon_bakiye_yaz(p_siparis_detay_id integer, p_lokasyon_id integer, p_lot_id integer, p_bakiye_zorunlu boolean) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_varyant_id INT;
BEGIN
    SELECT varyant_id INTO v_varyant_id
      FROM Siparis_Detaylari
     WHERE siparis_detay_id = p_siparis_detay_id;

    UPDATE Stok_Bakiyeleri b
       SET rezerve_miktar = (
               SELECT COALESCE(SUM(r.miktar), 0)
                 FROM Stok_Rezervasyonlari r
                 JOIN Siparis_Detaylari sd ON sd.siparis_detay_id = r.siparis_detay_id
                WHERE r.durum = 'AKTIF'
                  AND sd.varyant_id = b.varyant_id
                  AND r.lokasyon_id = b.lokasyon_id
                  AND r.lot_id IS NOT DISTINCT FROM b.lot_id)
     WHERE b.varyant_id = v_varyant_id
       AND b.lokasyon_id = p_lokasyon_id
       AND b.lot_id IS NOT DISTINCT FROM p_lot_id;

    -- Stok satırı olmayan bir yerden rezervasyon yapılamaz
    IF NOT FOUND AND p_bakiye_zorunlu THEN
        RAISE EXCEPTION 'Rezervasyon yapılamadı: varyant_id=%, lokasyon_id=%, lot_id=% için stok bakiyesi yok',
            v_varyant_id, p_lokasyon_id, COALESCE(p_lot_id::TEXT, 'yok');
    END IF;
END;
$$;


--
-- Name: fn_sayim_onay(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_sayim_onay() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
BEGIN
    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum <> 'ACIK' THEN
        RAISE EXCEPTION 'Sayım (%) % durumunda, durumu değiştirilemez; düzeltme yeni sayımla yapılır',
            NEW.sayim_no, OLD.durum;
    END IF;

    IF NEW.durum <> 'ONAYLANDI' THEN
        RETURN NULL;
    END IF;

    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Sayım hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    IF EXISTS (SELECT 1
                 FROM Stok_Sayim_Detaylari d
                 JOIN Depo_Lokasyonlari l ON l.lokasyon_id = d.lokasyon_id
                 JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
                WHERE d.sayim_id = NEW.sayim_id
                  AND b.depo_id <> NEW.depo_id) THEN
        RAISE EXCEPTION 'Sayım (%) onaylanamaz: sayılan depoda olmayan lokasyon satırı var', NEW.sayim_no;
    END IF;

    INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                  sayim_detay_id, kullanici_id)
    SELECT t.hareket_tipi_id, d.varyant_id, d.lokasyon_id, d.lot_id, abs(d.fark), d.sayim_detay_id, v_kullanici_id
      FROM Stok_Sayim_Detaylari d
      JOIN Hareket_Tipleri t ON t.kod = CASE WHEN d.fark > 0 THEN 'SAYIM_FAZLA' ELSE 'SAYIM_EKSIK' END
     WHERE d.sayim_id = NEW.sayim_id
       AND d.fark <> 0
     ORDER BY d.sayim_detay_id;

    RETURN NULL;
END;
$$;


--
-- Name: fn_sevk_uygunluk(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_sevk_uygunluk() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_lot_zorunlu BOOLEAN;
    v_skt_zorunlu BOOLEAN;
    v_lot_no VARCHAR(50);
    v_kalite_durumu VARCHAR(10);
    v_skt DATE;
    v_irsaliye_tipi VARCHAR(5);
    v_irsaliye_durum VARCHAR(10);
    v_siparis_miktar NUMERIC(14,3);
    v_mevcut_sevk NUMERIC(14,3);
BEGIN
    SELECT k.lot_zorunlu_mu, k.skt_zorunlu_mu
      INTO v_lot_zorunlu, v_skt_zorunlu
      FROM Urun_Varyantlari v
      JOIN Urunler u ON u.urun_id = v.urun_id
      JOIN Kategoriler k ON k.kategori_id = u.kategori_id
     WHERE v.varyant_id = NEW.varyant_id;

    -- Kural 1: Kategori lot zorunluluğu
    IF v_lot_zorunlu AND NEW.lot_id IS NULL THEN
        RAISE EXCEPTION 'Bu ürün kategorisi için lot numarası zorunludur (varyant_id=%).',
            NEW.varyant_id;
    END IF;

    IF NEW.lot_id IS NOT NULL THEN
        SELECT lot_no, kalite_durumu, son_kullanma_tarihi
          INTO v_lot_no, v_kalite_durumu, v_skt
          FROM Parti_Lotlar
         WHERE lot_id = NEW.lot_id;

        -- Kural 2: Kategori SKT zorunluluğu
        IF v_skt_zorunlu AND v_skt IS NULL THEN
            RAISE EXCEPTION 'Bu ürün kategorisi için son kullanma tarihi (SKT) zorunludur (lot=%).',
                v_lot_no;
        END IF;

        -- Kural 3: Lot kalite durumu ONAYLI olmalı
        IF v_kalite_durumu <> 'ONAYLI' THEN
            RAISE EXCEPTION 'Yalnızca ONAYLI kalite durumundaki lotlar sevk edilebilir (lot=%, durum=%).',
                v_lot_no, v_kalite_durumu;
        END IF;

        -- Kural 4: SKT geçmiş olamaz
        IF v_skt IS NOT NULL AND v_skt < CURRENT_DATE THEN
            RAISE EXCEPTION 'Son kullanma tarihi geçmiş lot sevk edilemez (lot=%, skt=%).',
                v_lot_no, v_skt;
        END IF;
    END IF;

    -- Kural 5: Aynı sipariş kaleminin toplam sevk miktarı sipariş miktarını aşamaz
    IF NEW.siparis_detay_id IS NOT NULL THEN
        SELECT irsaliye_tipi, durum
          INTO v_irsaliye_tipi, v_irsaliye_durum
          FROM Irsaliyeler
         WHERE irsaliye_id = NEW.irsaliye_id;

        IF v_irsaliye_tipi = 'SEVK' AND v_irsaliye_durum <> 'IPTAL' THEN
            SELECT miktar INTO v_siparis_miktar
              FROM Siparis_Detaylari
             WHERE siparis_detay_id = NEW.siparis_detay_id;

            SELECT COALESCE(SUM(d.miktar), 0) INTO v_mevcut_sevk
              FROM Irsaliye_Detaylari d
              JOIN Irsaliyeler i ON i.irsaliye_id = d.irsaliye_id
             WHERE d.siparis_detay_id = NEW.siparis_detay_id
               AND i.irsaliye_tipi = 'SEVK'
               AND i.durum <> 'IPTAL';

            IF v_mevcut_sevk + NEW.miktar > v_siparis_miktar THEN
                RAISE EXCEPTION 'Toplam sevk miktarı sipariş miktarını aşamaz (siparis_detay_id=%, siparis=%, mevcut_sevk=%, eklenen=%).',
                    NEW.siparis_detay_id, v_siparis_miktar, v_mevcut_sevk, NEW.miktar;
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_siparis_durum_tarihce(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_siparis_durum_tarihce() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
BEGIN
    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Sipariş durumu değiştirilemedi: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    INSERT INTO Siparis_Durum_Tarihcesi (siparis_id, eski_durum_id, yeni_durum_id, kullanici_id)
    VALUES (NEW.siparis_id, OLD.durum_id, NEW.durum_id, v_kullanici_id);

    RETURN NULL;  -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$;


--
-- Name: fn_siparis_onay(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_siparis_onay() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_eski_rezerve BOOLEAN;
    v_yeni_rezerve BOOLEAN;
    v_kalem RECORD;
    v_aday RECORD;
    v_kalan NUMERIC(14,3);
    v_kullanilabilir NUMERIC(14,3);
    v_ayrilan NUMERIC(14,3);
BEGIN
    SELECT stok_rezerve_eder_mi INTO v_eski_rezerve FROM Siparis_Durumlari WHERE durum_id = OLD.durum_id;
    SELECT stok_rezerve_eder_mi INTO v_yeni_rezerve FROM Siparis_Durumlari WHERE durum_id = NEW.durum_id;

    -- Rezerve eden durumdan çıkış (iptal ya da tamamlanma): sevk edilmemiş rezervasyonlar serbest bırakılır
    IF v_eski_rezerve AND NOT v_yeni_rezerve THEN
        UPDATE Stok_Rezervasyonlari r
           SET durum = 'IPTAL'
          FROM Siparis_Detaylari sd
         WHERE sd.siparis_detay_id = r.siparis_detay_id
           AND sd.siparis_id = NEW.siparis_id
           AND r.durum = 'AKTIF';
        RETURN NULL;
    END IF;

    IF v_eski_rezerve OR NOT v_yeni_rezerve THEN
        RETURN NULL;  -- rezerve eden durumlar arasında geçiş ya da rezerve etmeyen durumlar arasında geçiş
    END IF;

    FOR v_kalem IN
        SELECT sd.siparis_detay_id, sd.varyant_id, v.sku,
               fn_birim_cevir(v.urun_id, sd.birim_id, sd.miktar)
                 - COALESCE((SELECT SUM(r.miktar) FROM Stok_Rezervasyonlari r
                              WHERE r.siparis_detay_id = sd.siparis_detay_id
                                AND r.durum IN ('AKTIF', 'SEVK')), 0) AS ihtiyac
          FROM Siparis_Detaylari sd
          JOIN Urun_Varyantlari v ON v.varyant_id = sd.varyant_id
         WHERE sd.siparis_id = NEW.siparis_id
         ORDER BY sd.siparis_detay_id
    LOOP
        v_kalan := v_kalem.ihtiyac;
        CONTINUE WHEN v_kalan <= 0;

        -- Adaylar: satıcının bu varyanttaki FEFO lotları ve lotsuz bakiyeleri. Satırlar stok_id sırasıyla kilitlenir
        -- (aynı anda onaylanan iki sipariş aynı sırayla kilitleyeceği için kilitlenme döngüsü oluşmaz).
        PERFORM 1
           FROM Stok_Bakiyeleri sb
          WHERE sb.stok_id IN (SELECT f.stok_id FROM vw_fefo_envanter f
                                WHERE f.isletme_id = NEW.satici_isletme_id AND f.varyant_id = v_kalem.varyant_id
                               UNION ALL
                               SELECT b.stok_id FROM Stok_Bakiyeleri b
                                 JOIN Depo_Lokasyonlari l ON l.lokasyon_id = b.lokasyon_id
                                 JOIN Depo_Bolgeleri bo ON bo.bolge_id = l.bolge_id
                                 JOIN Depolar d ON d.depo_id = bo.depo_id
                                 JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
                                WHERE s.isletme_id = NEW.satici_isletme_id AND b.varyant_id = v_kalem.varyant_id
                                  AND b.lot_id IS NULL AND b.kullanilabilir_miktar > 0)
          ORDER BY sb.stok_id
            FOR UPDATE;

        FOR v_aday IN
            SELECT f.stok_id, f.lokasyon_id, f.lot_id, f.son_kullanma_tarihi AS skt
              FROM vw_fefo_envanter f
             WHERE f.isletme_id = NEW.satici_isletme_id AND f.varyant_id = v_kalem.varyant_id
            UNION ALL
            SELECT b.stok_id, b.lokasyon_id, NULL, NULL
              FROM Stok_Bakiyeleri b
              JOIN Depo_Lokasyonlari l ON l.lokasyon_id = b.lokasyon_id
              JOIN Depo_Bolgeleri bo ON bo.bolge_id = l.bolge_id
              JOIN Depolar d ON d.depo_id = bo.depo_id
              JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
             WHERE s.isletme_id = NEW.satici_isletme_id AND b.varyant_id = v_kalem.varyant_id
               AND b.lot_id IS NULL AND b.kullanilabilir_miktar > 0
             ORDER BY skt ASC NULLS LAST, lot_id, stok_id
        LOOP
            EXIT WHEN v_kalan <= 0;
            -- Kilitten sonra güncel kullanılabilir miktar okunur (başka işlem az önce ayırmış olabilir)
            SELECT kullanilabilir_miktar INTO v_kullanilabilir FROM Stok_Bakiyeleri WHERE stok_id = v_aday.stok_id;
            v_ayrilan := LEAST(v_kullanilabilir, v_kalan);
            IF v_ayrilan > 0 THEN
                INSERT INTO Stok_Rezervasyonlari (siparis_detay_id, lokasyon_id, lot_id, miktar)
                VALUES (v_kalem.siparis_detay_id, v_aday.lokasyon_id, v_aday.lot_id, v_ayrilan);
                v_kalan := v_kalan - v_ayrilan;
            END IF;
        END LOOP;

        IF v_kalan > 0 THEN
            RAISE EXCEPTION 'Sipariş (%) onaylanamaz: % için yeterli stok yok (istenen %, eksik %)',
                NEW.siparis_no, v_kalem.sku, v_kalem.ihtiyac, v_kalan
                USING HINT = 'Yalnızca ONAYLI, son kullanma tarihi geçmemiş lotlar rezerve edilir.';
        END IF;
    END LOOP;

    RETURN NULL;
END;
$$;


--
-- Name: fn_siparis_onay_risk(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_siparis_onay_risk() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_toplam_limit NUMERIC(16,2);
    v_engelle_mi BOOLEAN;
    v_bakiye NUMERIC(15,2);
BEGIN
    IF (SELECT stok_rezerve_eder_mi FROM Siparis_Durumlari WHERE durum_id = OLD.durum_id)
       OR NOT (SELECT stok_rezerve_eder_mi FROM Siparis_Durumlari WHERE durum_id = NEW.durum_id) THEN
        RETURN NEW;
    END IF;

    SELECT toplam_limit, siparis_engelle_mi INTO v_toplam_limit, v_engelle_mi
      FROM Cari_Risk_Limitleri
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id = NEW.alici_isletme_id
       AND para_birimi_id = NEW.para_birimi_id;

    IF NOT FOUND OR NOT v_engelle_mi THEN
        RETURN NEW;
    END IF;

    SELECT COALESCE(bakiye, 0) INTO v_bakiye
      FROM vw_cari_bakiye
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id = NEW.alici_isletme_id
       AND para_birimi_id = NEW.para_birimi_id;
    v_bakiye := COALESCE(v_bakiye, 0);

    IF v_bakiye + NEW.genel_toplam > v_toplam_limit THEN
        RAISE EXCEPTION 'Sipariş (%) onaylanamaz: cari risk limiti aşılıyor (bakiye %, sipariş %, limit %)',
            NEW.siparis_no, v_bakiye, NEW.genel_toplam, v_toplam_limit;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: fn_stok_hareket_bakiye(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_stok_hareket_bakiye() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_yon SMALLINT;
    v_degisim NUMERIC(14,3);
BEGIN
    SELECT yon INTO v_yon
      FROM Hareket_Tipleri
     WHERE hareket_tipi_id = NEW.hareket_tipi_id;

    v_degisim := NEW.miktar * v_yon;

    -- Önce var olan bakiye güncellenir. Tek adımlık INSERT ... ON CONFLICT kullanılamaz: eklenmek istenen
    -- satır (çıkışta eksi miktar) çakışma denetiminden önce CHECK kısıtına takılır ve stok olsa bile her çıkış reddedilir.
    UPDATE Stok_Bakiyeleri
       SET fiziksel_miktar = fiziksel_miktar + v_degisim
     WHERE varyant_id = NEW.varyant_id
       AND lokasyon_id = NEW.lokasyon_id
       AND lot_id IS NOT DISTINCT FROM NEW.lot_id;

    IF NOT FOUND THEN
        -- Bakiye satırı yoksa stok 0 sayılır: çıkışta eksi değer chk_stok_bakiyeleri_fiziksel kısıtına takılır.
        -- Aynı anda ilk girişi yapan iki işlem için ON CONFLICT ile birleştirilir.
        INSERT INTO Stok_Bakiyeleri (varyant_id, lokasyon_id, lot_id, fiziksel_miktar)
        VALUES (NEW.varyant_id, NEW.lokasyon_id, NEW.lot_id, v_degisim)
        ON CONFLICT ON CONSTRAINT uq_stok_bakiyeleri_varyant_lokasyon_lot
        DO UPDATE SET fiziksel_miktar = Stok_Bakiyeleri.fiziksel_miktar + EXCLUDED.fiziksel_miktar;
    END IF;

    RETURN NULL;
END;
$$;


--
-- Name: fn_transfer_hareket(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_transfer_hareket() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
BEGIN
    IF NEW.durum = OLD.durum THEN
        RETURN NULL;
    END IF;

    IF OLD.durum IN ('TAMAM', 'IPTAL')
       OR (OLD.durum = 'YOLDA' AND NEW.durum <> 'TAMAM')
       OR (NEW.durum = 'TAMAM' AND OLD.durum <> 'YOLDA') THEN
        RAISE EXCEPTION 'Transfer (%) % durumundan % durumuna geçemez', NEW.transfer_no, OLD.durum, NEW.durum;
    END IF;

    IF NEW.durum NOT IN ('YOLDA', 'TAMAM') THEN
        RETURN NULL;
    END IF;

    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Transfer hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    IF NEW.durum = 'YOLDA' THEN
        INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                      transfer_detay_id, kullanici_id)
        SELECT (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'TRANSFER_CIKIS'),
               varyant_id, kaynak_lokasyon_id, lot_id, gonderilen_miktar, transfer_detay_id, v_kullanici_id
          FROM Transfer_Detaylari
         WHERE transfer_id = NEW.transfer_id
         ORDER BY transfer_detay_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Transfer (%) yola çıkamaz: kalemi yok', NEW.transfer_no;
        END IF;
    ELSE
        IF EXISTS (SELECT 1 FROM Transfer_Detaylari
                    WHERE transfer_id = NEW.transfer_id
                      AND (teslim_alinan_miktar IS NULL
                           OR (teslim_alinan_miktar > 0 AND hedef_lokasyon_id IS NULL))) THEN
            RAISE EXCEPTION 'Transfer (%) tamamlanamaz: teslim alınan miktarı ya da hedef lokasyonu girilmemiş kalem var',
                NEW.transfer_no;
        END IF;

        INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar,
                                      transfer_detay_id, kullanici_id)
        SELECT (SELECT hareket_tipi_id FROM Hareket_Tipleri WHERE kod = 'TRANSFER_GIRIS'),
               varyant_id, hedef_lokasyon_id, lot_id, teslim_alinan_miktar, transfer_detay_id, v_kullanici_id
          FROM Transfer_Detaylari
         WHERE transfer_id = NEW.transfer_id
           AND teslim_alinan_miktar > 0
         ORDER BY transfer_detay_id;
    END IF;

    RETURN NULL;
END;
$$;


--
-- Name: fn_transfer_kontrol(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_transfer_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_transfer Depo_Transferleri%ROWTYPE;
    v_depo_id INT;
BEGIN
    SELECT * INTO v_transfer
      FROM Depo_Transferleri
     WHERE transfer_id = NEW.transfer_id
       FOR SHARE;

    IF TG_OP = 'UPDATE' AND NEW.transfer_id <> OLD.transfer_id THEN
        RAISE EXCEPTION 'Transfer kalemi (transfer_detay_id=%) başka bir transfere taşınamaz', OLD.transfer_detay_id;
    END IF;

    IF v_transfer.durum IN ('TAMAM', 'IPTAL')
       OR (v_transfer.durum = 'YOLDA' AND TG_OP = 'INSERT')
       OR (v_transfer.durum = 'YOLDA'
           AND (NEW.varyant_id, NEW.lot_id, NEW.kaynak_lokasyon_id, NEW.gonderilen_miktar)
               IS DISTINCT FROM (OLD.varyant_id, OLD.lot_id, OLD.kaynak_lokasyon_id, OLD.gonderilen_miktar)) THEN
        RAISE EXCEPTION 'Transfer (%) % durumunda, kalemi eklenemez ya da değiştirilemez',
            v_transfer.transfer_no, v_transfer.durum;
    END IF;

    IF (SELECT count(DISTINCT s.isletme_id)
          FROM Depolar d
          JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
         WHERE d.depo_id IN (v_transfer.kaynak_depo_id, v_transfer.hedef_depo_id)) > 1 THEN
        RAISE EXCEPTION 'Transfer (%) farklı işletmelerin depoları arasında yapılamaz', v_transfer.transfer_no;
    END IF;

    SELECT b.depo_id INTO v_depo_id
      FROM Depo_Lokasyonlari l
      JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
     WHERE l.lokasyon_id = NEW.kaynak_lokasyon_id;

    IF v_depo_id <> v_transfer.kaynak_depo_id THEN
        RAISE EXCEPTION 'Kaynak lokasyon (lokasyon_id=%) transferin (%) kaynak deposunda değil',
            NEW.kaynak_lokasyon_id, v_transfer.transfer_no;
    END IF;

    SELECT b.depo_id INTO v_depo_id
      FROM Depo_Lokasyonlari l
      JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
     WHERE l.lokasyon_id = NEW.hedef_lokasyon_id;

    IF v_depo_id <> v_transfer.hedef_depo_id THEN
        RAISE EXCEPTION 'Hedef lokasyon (lokasyon_id=%) transferin (%) hedef deposunda değil',
            NEW.hedef_lokasyon_id, v_transfer.transfer_no;
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: sp_irsaliyelerden_fatura_kes(integer[], date, integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_irsaliyelerden_fatura_kes(IN p_irsaliye_idler integer[], IN p_kesim_tarihi date DEFAULT CURRENT_DATE, IN p_vade_gun integer DEFAULT 30, INOUT p_fatura_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_irsaliye Irsaliyeler%ROWTYPE;
    v_satici_id INT;
    v_alici_id INT;
    v_adres_id INT;
    v_para_birimi_id SMALLINT;
    v_para_birimi_sayisi INT;
    v_kur NUMERIC(12,4);
BEGIN
    PERFORM 1
       FROM Irsaliyeler
      WHERE irsaliye_id = ANY(p_irsaliye_idler)
      ORDER BY irsaliye_id
        FOR UPDATE;

    IF NOT FOUND
       OR (SELECT count(*) FROM Irsaliyeler WHERE irsaliye_id = ANY(p_irsaliye_idler))
          <> (SELECT count(DISTINCT x) FROM unnest(p_irsaliye_idler) AS x) THEN
        RAISE EXCEPTION 'İrsaliye listesi boş ya da listede olmayan bir irsaliye var (%)', p_irsaliye_idler;
    END IF;

    SELECT * INTO v_irsaliye
      FROM Irsaliyeler
     WHERE irsaliye_id = ANY(p_irsaliye_idler)
       AND durum <> 'ONAYLANDI'
     LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION 'Yalnızca ONAYLANDI durumundaki irsaliye faturalanır (%, durum: %)',
            v_irsaliye.irsaliye_no, v_irsaliye.durum;
    END IF;

    IF (SELECT count(DISTINCT (gonderen_isletme_id, alici_isletme_id, irsaliye_tipi))
          FROM Irsaliyeler
         WHERE irsaliye_id = ANY(p_irsaliye_idler)) > 1 THEN
        RAISE EXCEPTION 'İrsaliyeler tek faturada birleştirilemez: gönderen, alıcı ve irsaliye tipi aynı olmalı';
    END IF;

    SELECT * INTO v_irsaliye
      FROM Irsaliyeler
     WHERE irsaliye_id = ANY(p_irsaliye_idler)
     LIMIT 1;

    IF v_irsaliye.irsaliye_tipi = 'IADE' THEN
        v_satici_id := v_irsaliye.alici_isletme_id;
        v_alici_id := v_irsaliye.gonderen_isletme_id;
    ELSE
        v_satici_id := v_irsaliye.gonderen_isletme_id;
        v_alici_id := v_irsaliye.alici_isletme_id;
    END IF;

    SELECT adres_id INTO v_adres_id
      FROM Adresler
     WHERE isletme_id = v_irsaliye.alici_isletme_id
     ORDER BY CASE adres_tipi WHEN 'FATURA' THEN 1 WHEN 'MERKEZ' THEN 2 ELSE 3 END, adres_id
     LIMIT 1;

    SELECT min(v.para_birimi_id), count(DISTINCT v.para_birimi_id) INTO v_para_birimi_id, v_para_birimi_sayisi
      FROM Irsaliye_Detaylari d
      JOIN Urun_Varyantlari v ON v.varyant_id = d.varyant_id
     WHERE d.irsaliye_id = ANY(p_irsaliye_idler);

    IF v_para_birimi_sayisi > 1 THEN
        RAISE EXCEPTION 'İrsaliyelerdeki ürünler farklı para birimlerinde, tek faturada birleştirilemez';
    ELSIF v_para_birimi_sayisi = 0 THEN
        RAISE EXCEPTION 'İrsaliyelerin kalemi yok (%)', p_irsaliye_idler;
    END IF;

    SELECT CASE WHEN p.kod_iso = 'TRY' THEN 1
                ELSE (SELECT k.satis
                        FROM Doviz_Kurlari k
                       WHERE k.para_birimi_id = p.para_birimi_id
                         AND k.kur_tarihi <= p_kesim_tarihi
                       ORDER BY k.kur_tarihi DESC
                       LIMIT 1) END
      INTO v_kur
      FROM Para_Birimleri p
     WHERE p.para_birimi_id = v_para_birimi_id;

    IF v_kur IS NULL THEN
        RAISE EXCEPTION 'Fatura tarihi (%) için döviz kuru tanımlı değil', p_kesim_tarihi;
    END IF;

    p_fatura_id := nextval(pg_get_serial_sequence('faturalar', 'fatura_id'));
    INSERT INTO Faturalar (fatura_id, fatura_no, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id,
                           fatura_adres_id, para_birimi_id, kur_degeri, kesim_tarihi, vade_tarihi)
    VALUES (p_fatura_id,
            'FTR' || to_char(p_kesim_tarihi, 'YYYY') || lpad(p_fatura_id::TEXT, 6, '0'),
            CASE v_irsaliye.irsaliye_tipi WHEN 'IADE' THEN 'IADE' ELSE 'SATIS' END,
            'TEMEL', v_irsaliye.gonderen_isletme_id, v_irsaliye.alici_isletme_id,
            v_adres_id, v_para_birimi_id, v_kur, p_kesim_tarihi, p_kesim_tarihi + p_vade_gun);

    INSERT INTO Fatura_Detaylari (fatura_id, irsaliye_detay_id, miktar, birim_fiyat, kdv_orani)
    SELECT p_fatura_id, d.irsaliye_detay_id, k.kalan,
           CASE WHEN sd.mal_fazlasi_mi THEN 0
                ELSE fn_efektif_birim_fiyat(v_satici_id, v_alici_id, d.varyant_id, d.birim_id,
                                            k.kalan, i.sevk_tarihi::DATE) END,
           fn_gecerli_vergi_orani(u.kdv_vergi_id, i.sevk_tarihi::DATE)
      FROM Irsaliyeler i
      JOIN Irsaliye_Detaylari d ON d.irsaliye_id = i.irsaliye_id
      JOIN Urun_Varyantlari v ON v.varyant_id = d.varyant_id
      JOIN Urunler u ON u.urun_id = v.urun_id
      LEFT JOIN Siparis_Detaylari sd ON sd.siparis_detay_id = d.siparis_detay_id
     CROSS JOIN LATERAL (
           SELECT COALESCE(d.teslim_alinan_miktar, d.miktar) - COALESCE(SUM(fd.miktar), 0) AS kalan
             FROM Fatura_Detaylari fd
             JOIN Faturalar f ON f.fatura_id = fd.fatura_id
            WHERE fd.irsaliye_detay_id = d.irsaliye_detay_id
              AND f.durum <> 'IPTAL') k
     WHERE i.irsaliye_id = ANY(p_irsaliye_idler)
       AND k.kalan > 0
     ORDER BY d.irsaliye_detay_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'İrsaliyelerde faturalanacak kalem kalmamış (%)', p_irsaliye_idler;
    END IF;
END;
$$;


--
-- Name: sp_odeme_kaydet(integer, integer, integer, integer, numeric, date, integer[], numeric[], integer, integer, integer, integer, integer, character varying, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_odeme_kaydet(IN p_odeyen_id integer, IN p_alan_id integer, IN p_yontem_id integer, IN p_para_birimi_id integer, IN p_tutar numeric, IN p_odeme_tarihi date DEFAULT CURRENT_DATE, IN p_fatura_idler integer[] DEFAULT NULL::integer[], IN p_kapatma_tutarlari numeric[] DEFAULT NULL::numeric[], IN p_odeyen_kasa_id integer DEFAULT NULL::integer, IN p_odeyen_banka_hesap_id integer DEFAULT NULL::integer, IN p_alan_kasa_id integer DEFAULT NULL::integer, IN p_alan_banka_hesap_id integer DEFAULT NULL::integer, IN p_cek_senet_id integer DEFAULT NULL::integer, IN p_dekont_no character varying DEFAULT NULL::character varying, INOUT p_odeme_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_kapatma_toplami NUMERIC;
    v_fatura_id INT;
    v_kur NUMERIC(12,4);
BEGIN
    IF COALESCE(cardinality(p_fatura_idler), 0) <> COALESCE(cardinality(p_kapatma_tutarlari), 0) THEN
        RAISE EXCEPTION 'Her fatura için bir kapatma tutarı verilmeli (fatura: %, tutar: %)',
            COALESCE(cardinality(p_fatura_idler), 0), COALESCE(cardinality(p_kapatma_tutarlari), 0);
    END IF;

    SELECT COALESCE(SUM(t), 0) INTO v_kapatma_toplami
      FROM unnest(p_kapatma_tutarlari) AS t;

    IF v_kapatma_toplami > p_tutar THEN
        RAISE EXCEPTION 'Kapatma toplamı (%) ödeme tutarını (%) aşamaz', v_kapatma_toplami, p_tutar;
    END IF;

    PERFORM 1
       FROM Faturalar
      WHERE fatura_id = ANY(p_fatura_idler)
      ORDER BY fatura_id
        FOR UPDATE;

    SELECT x.fatura_id INTO v_fatura_id
      FROM unnest(p_fatura_idler) AS x(fatura_id)
      LEFT JOIN Faturalar f ON f.fatura_id = x.fatura_id
     WHERE f.durum IS DISTINCT FROM 'ONAYLANDI'
        OR f.para_birimi_id <> p_para_birimi_id
     LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION 'Fatura (fatura_id=%) kapatılamaz: onaylı bir fatura olmalı ve para birimi ödemeyle aynı olmalı',
            v_fatura_id;
    END IF;

    SELECT CASE WHEN p.kod_iso = 'TRY' THEN 1
                ELSE (SELECT k.satis
                        FROM Doviz_Kurlari k
                       WHERE k.para_birimi_id = p.para_birimi_id
                         AND k.kur_tarihi <= p_odeme_tarihi
                       ORDER BY k.kur_tarihi DESC
                       LIMIT 1) END
      INTO v_kur
      FROM Para_Birimleri p
     WHERE p.para_birimi_id = p_para_birimi_id;

    IF v_kur IS NULL THEN
        RAISE EXCEPTION 'Para birimi (para_birimi_id=%) için % tarihinde kur bulunamadı', p_para_birimi_id, p_odeme_tarihi;
    END IF;

    p_odeme_id := nextval(pg_get_serial_sequence('odemeler', 'odeme_id'));
    INSERT INTO Odemeler (odeme_id, odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, kur_degeri,
                          tutar, odeme_tarihi, dekont_no, cek_senet_id, odeyen_kasa_id, odeyen_banka_hesap_id,
                          alan_kasa_id, alan_banka_hesap_id)
    VALUES (p_odeme_id,
            'ODM-' || to_char(p_odeme_tarihi, 'YYYY') || '-' || lpad(p_odeme_id::TEXT, 6, '0'),
            p_odeyen_id, p_alan_id, p_yontem_id, p_para_birimi_id, v_kur,
            p_tutar, p_odeme_tarihi, p_dekont_no, p_cek_senet_id, p_odeyen_kasa_id, p_odeyen_banka_hesap_id,
            p_alan_kasa_id, p_alan_banka_hesap_id);

    INSERT INTO Odeme_Kapatmalari (odeme_id, fatura_id, tutar)
    SELECT p_odeme_id, k.fatura_id, k.tutar
      FROM unnest(p_fatura_idler, p_kapatma_tutarlari) AS k(fatura_id, tutar);
END;
$$;


--
-- Name: sp_stok_hareketi_yaz(integer, integer, integer, character varying, numeric, numeric, bigint); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_stok_hareketi_yaz(IN p_lokasyon_id integer, IN p_varyant_id integer, IN p_lot_id integer, IN p_yon character varying, IN p_miktar numeric, IN p_birim_maliyet numeric DEFAULT NULL::numeric, INOUT p_hareket_id bigint DEFAULT NULL::bigint)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
    v_kullanici_isletme_id INT;
    v_depo_id INT;
    v_depo_isletme_id INT;
    v_fiziksel NUMERIC(14,3) := 0;
    v_kullanilabilir NUMERIC(14,3) := 0;
    v_sayim_id INT;
    v_sayim_detay_id INT;
BEGIN
    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Stok hareketi yazılamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;
    IF p_yon IS NULL OR p_yon NOT IN ('GIRIS', 'CIKIS') THEN
        RAISE EXCEPTION 'Hareket yönü GIRIS ya da CIKIS olmalı (verilen: %)', p_yon;
    END IF;
    IF p_miktar IS NULL OR p_miktar <= 0 THEN
        RAISE EXCEPTION 'Hareket miktarı sıfırdan büyük olmalı (verilen: %)', p_miktar;
    END IF;

    SELECT isletme_id INTO v_kullanici_isletme_id
      FROM Kullanicilar
     WHERE kullanici_id = v_kullanici_id AND aktif_mi;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Stok hareketi yazılamadı: kullanıcı (kullanici_id=%) yok ya da pasif', v_kullanici_id;
    END IF;

    -- Lokasyon -> bölge -> depo -> şube -> işletme
    SELECT d.depo_id, s.isletme_id INTO v_depo_id, v_depo_isletme_id
      FROM Depo_Lokasyonlari l
      JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
      JOIN Depolar d ON d.depo_id = b.depo_id
      JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
     WHERE l.lokasyon_id = p_lokasyon_id AND l.aktif_mi;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Lokasyon bulunamadı ya da pasif (lokasyon_id=%)', p_lokasyon_id;
    END IF;
    IF v_depo_isletme_id <> v_kullanici_isletme_id THEN
        RAISE EXCEPTION 'Lokasyon (lokasyon_id=%) kullanıcının işletmesine ait değil', p_lokasyon_id;
    END IF;

    -- Bakiye satırı kilitlenir: aynı rafa aynı anda yazan ikinci işlem eski miktarı okumasın
    SELECT fiziksel_miktar, kullanilabilir_miktar INTO v_fiziksel, v_kullanilabilir
      FROM Stok_Bakiyeleri
     WHERE varyant_id = p_varyant_id
       AND lokasyon_id = p_lokasyon_id
       AND lot_id IS NOT DISTINCT FROM p_lot_id
       FOR UPDATE;
    v_fiziksel := COALESCE(v_fiziksel, 0);
    v_kullanilabilir := COALESCE(v_kullanilabilir, 0);

    -- Rezerve edilmiş stok elle çıkılamaz; rezervasyon sipariş sevkinde serbest kalır
    IF p_yon = 'CIKIS' AND p_miktar > v_kullanilabilir THEN
        RAISE EXCEPTION 'Yetersiz stok: kullanılabilir %, çıkılmak istenen %', v_kullanilabilir, p_miktar;
    END IF;

    v_sayim_id := nextval(pg_get_serial_sequence('stok_sayimlari', 'sayim_id'));
    INSERT INTO Stok_Sayimlari (sayim_id, sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum)
    VALUES (v_sayim_id, 'MAN-' || lpad(v_sayim_id::TEXT, 6, '0'), v_depo_id, 'SPOT', v_kullanici_id, now(), 'ONAYLANDI');

    INSERT INTO Stok_Sayim_Detaylari (sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar)
    VALUES (v_sayim_id, p_lokasyon_id, p_varyant_id, p_lot_id, v_fiziksel,
            v_fiziksel + CASE WHEN p_yon = 'GIRIS' THEN p_miktar ELSE -p_miktar END)
    RETURNING sayim_detay_id INTO v_sayim_detay_id;

    INSERT INTO Stok_Hareketleri (hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, birim_maliyet,
                                  sayim_detay_id, kullanici_id)
    VALUES ((SELECT hareket_tipi_id FROM Hareket_Tipleri
              WHERE kod = CASE WHEN p_yon = 'GIRIS' THEN 'SAYIM_FAZLA' ELSE 'SAYIM_EKSIK' END),
            p_varyant_id, p_lokasyon_id, p_lot_id, p_miktar, p_birim_maliyet,
            v_sayim_detay_id, v_kullanici_id)
    RETURNING hareket_id INTO p_hareket_id;
END;
$$;


--
-- Name: sp_tekliften_siparis_olustur(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_tekliften_siparis_olustur(IN p_teklif_id integer, INOUT p_siparis_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_teklif Teklifler%ROWTYPE;
    v_kullanici_id INT := NULLIF(current_setting('app.kullanici_id', true), '')::INT;
    v_teslimat_adres_id INT;
    v_fatura_adres_id INT;
BEGIN
    IF v_kullanici_id IS NULL THEN
        RAISE EXCEPTION 'Sipariş oluşturulamadı: app.kullanici_id ayarlanmamış'
            USING HINT = 'Önce SET app.kullanici_id = ''<kullanıcı kimliği>'' çalıştırın.';
    END IF;

    -- Satır kilitlenir: iki kişi aynı teklifi aynı anda siparişe çeviremez
    SELECT * INTO v_teklif FROM Teklifler WHERE teklif_id = p_teklif_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Teklif bulunamadı (teklif_id=%)', p_teklif_id;
    END IF;

    IF v_teklif.durum <> 'KABUL' THEN
        RAISE EXCEPTION 'Yalnızca KABUL edilen teklif siparişe çevrilir (% rev. %, durum: %)',
            v_teklif.teklif_no, v_teklif.revizyon_no, v_teklif.durum;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Teklif_Detaylari WHERE teklif_id = p_teklif_id) THEN
        RAISE EXCEPTION 'Teklifin kalemi yok (% rev. %)', v_teklif.teklif_no, v_teklif.revizyon_no;
    END IF;

    SELECT adres_id INTO v_teslimat_adres_id
      FROM Adresler
     WHERE isletme_id = v_teklif.alici_isletme_id
     ORDER BY CASE adres_tipi WHEN 'SEVK' THEN 1 WHEN 'MERKEZ' THEN 2 ELSE 3 END, adres_id
     LIMIT 1;

    SELECT adres_id INTO v_fatura_adres_id
      FROM Adresler
     WHERE isletme_id = v_teklif.alici_isletme_id
     ORDER BY CASE adres_tipi WHEN 'FATURA' THEN 1 WHEN 'MERKEZ' THEN 2 ELSE 3 END, adres_id
     LIMIT 1;

    IF v_teslimat_adres_id IS NULL THEN
        RAISE EXCEPTION 'Alıcı işletmenin kayıtlı adresi yok (isletme_id=%)', v_teklif.alici_isletme_id;
    END IF;

    INSERT INTO Siparisler (siparis_no, alici_isletme_id, satici_isletme_id, teklif_id,
                            teslimat_adres_id, fatura_adres_id, durum_id,
                            para_birimi_id, kur_degeri, olusturan_id)
    VALUES (
        format('SIP-%s-T%s', to_char(now(), 'YYYY'), lpad(p_teklif_id::TEXT, 6, '0')),
        v_teklif.alici_isletme_id, v_teklif.satici_isletme_id, p_teklif_id,
        v_teslimat_adres_id, v_fatura_adres_id,
        (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK'),
        v_teklif.para_birimi_id, v_teklif.kur_degeri, v_kullanici_id
    )
    RETURNING siparis_id INTO p_siparis_id;

    -- Fiyat, iskonto ve KDV teklifteki değerleriyle kopyalanır. genel_toplam'ı trg_belge_toplam hesaplar.
    INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani)
    SELECT p_siparis_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani
      FROM Teklif_Detaylari
     WHERE teklif_id = p_teklif_id
     ORDER BY teklif_detay_id;

    UPDATE Teklifler SET durum = 'SIPARIS' WHERE teklif_id = p_teklif_id;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: adresler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.adresler (
    adres_id integer NOT NULL,
    isletme_id integer NOT NULL,
    ilce_id integer NOT NULL,
    adres_tipi character varying(10) NOT NULL,
    baslik character varying(80),
    acik_adres character varying(250) NOT NULL,
    posta_kodu character varying(10),
    CONSTRAINT chk_adresler_tip CHECK (((adres_tipi)::text = ANY ((ARRAY['MERKEZ'::character varying, 'FATURA'::character varying, 'SEVK'::character varying, 'SUBE'::character varying])::text[])))
);


--
-- Name: adresler_adres_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.adresler_adres_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: adresler_adres_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.adresler_adres_id_seq OWNED BY public.adresler.adres_id;


--
-- Name: banka_hesaplari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.banka_hesaplari (
    banka_hesap_id integer NOT NULL,
    isletme_id integer NOT NULL,
    banka_id smallint NOT NULL,
    para_birimi_id smallint NOT NULL,
    iban character varying(34) NOT NULL,
    hesap_tipi character varying(8) NOT NULL,
    CONSTRAINT chk_banka_hesaplari_iban CHECK (((iban)::text ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'::text)),
    CONSTRAINT chk_banka_hesaplari_tip CHECK (((hesap_tipi)::text = ANY ((ARRAY['VADESIZ'::character varying, 'VADELI'::character varying, 'DBS'::character varying, 'POS'::character varying])::text[])))
);


--
-- Name: banka_hesaplari_banka_hesap_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.banka_hesaplari_banka_hesap_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: banka_hesaplari_banka_hesap_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.banka_hesaplari_banka_hesap_id_seq OWNED BY public.banka_hesaplari.banka_hesap_id;


--
-- Name: bankalar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bankalar (
    banka_id smallint NOT NULL,
    eft_kodu character varying(5) NOT NULL,
    ad character varying(100) NOT NULL
);


--
-- Name: bankalar_banka_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.bankalar_banka_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bankalar_banka_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.bankalar_banka_id_seq OWNED BY public.bankalar.banka_id;


--
-- Name: birimler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.birimler (
    birim_id smallint NOT NULL,
    kod character varying(10) NOT NULL,
    ad character varying(40) NOT NULL,
    unece_kodu character varying(5),
    kesirli_mi boolean DEFAULT false NOT NULL
);


--
-- Name: birimler_birim_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.birimler_birim_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: birimler_birim_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.birimler_birim_id_seq OWNED BY public.birimler.birim_id;


--
-- Name: cari_hareketler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cari_hareketler (
    cari_hareket_id bigint NOT NULL,
    alacakli_isletme_id integer NOT NULL,
    borclu_isletme_id integer NOT NULL,
    fatura_id integer,
    odeme_id integer,
    ters_kayit_mi boolean DEFAULT false NOT NULL,
    para_birimi_id smallint NOT NULL,
    borc_tutari numeric(15,2) DEFAULT 0 NOT NULL,
    alacak_tutari numeric(15,2) DEFAULT 0 NOT NULL,
    kur_degeri numeric(12,4) DEFAULT 1 NOT NULL,
    vade_tarihi date,
    islem_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_cari_hareketler_alacak_tutari CHECK ((alacak_tutari >= (0)::numeric)),
    CONSTRAINT chk_cari_hareketler_borc_tutari CHECK ((borc_tutari >= (0)::numeric)),
    CONSTRAINT chk_cari_hareketler_borc_veya_alacak CHECK (((borc_tutari > (0)::numeric) <> (alacak_tutari > (0)::numeric))),
    CONSTRAINT chk_cari_hareketler_kur_degeri CHECK ((kur_degeri > (0)::numeric)),
    CONSTRAINT chk_cari_hareketler_taraflar_farkli CHECK ((alacakli_isletme_id <> borclu_isletme_id)),
    CONSTRAINT chk_cari_hareketler_tek_belge CHECK ((num_nonnulls(fatura_id, odeme_id) <= 1))
);


--
-- Name: cari_hareketler_cari_hareket_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cari_hareketler_cari_hareket_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cari_hareketler_cari_hareket_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cari_hareketler_cari_hareket_id_seq OWNED BY public.cari_hareketler.cari_hareket_id;


--
-- Name: cari_risk_limitleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cari_risk_limitleri (
    risk_id integer NOT NULL,
    alacakli_isletme_id integer NOT NULL,
    borclu_isletme_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    acik_hesap_limiti numeric(16,2) DEFAULT 0 NOT NULL,
    cek_senet_limiti numeric(16,2) DEFAULT 0 NOT NULL,
    toplam_limit numeric(16,2) GENERATED ALWAYS AS ((acik_hesap_limiti + cek_senet_limiti)) STORED,
    siparis_engelle_mi boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_cari_risk_acik_hesap CHECK ((acik_hesap_limiti >= (0)::numeric)),
    CONSTRAINT chk_cari_risk_cek_senet CHECK ((cek_senet_limiti >= (0)::numeric)),
    CONSTRAINT chk_cari_risk_farkli_taraf CHECK ((alacakli_isletme_id <> borclu_isletme_id))
);


--
-- Name: cari_risk_limitleri_risk_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cari_risk_limitleri_risk_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cari_risk_limitleri_risk_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cari_risk_limitleri_risk_id_seq OWNED BY public.cari_risk_limitleri.risk_id;


--
-- Name: cek_senetler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cek_senetler (
    cek_senet_id integer NOT NULL,
    evrak_tipi character varying(5) NOT NULL,
    portfoy_no character varying(30) NOT NULL,
    seri_no character varying(40) NOT NULL,
    banka_id smallint,
    kesideci_isletme_id integer NOT NULL,
    alacakli_isletme_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    tutar numeric(15,2) NOT NULL,
    duzenleme_tarihi date NOT NULL,
    vade_tarihi date NOT NULL,
    durum character varying(12) DEFAULT 'PORTFOYDE'::character varying NOT NULL,
    CONSTRAINT chk_cek_senetler_cek_banka CHECK ((((evrak_tipi)::text <> 'CEK'::text) OR (banka_id IS NOT NULL))),
    CONSTRAINT chk_cek_senetler_durum CHECK (((durum)::text = ANY ((ARRAY['PORTFOYDE'::character varying, 'TAHSILDE'::character varying, 'ODENDI'::character varying, 'KARSILIKSIZ'::character varying, 'IADE'::character varying])::text[]))),
    CONSTRAINT chk_cek_senetler_taraflar CHECK ((alacakli_isletme_id <> kesideci_isletme_id)),
    CONSTRAINT chk_cek_senetler_tip CHECK (((evrak_tipi)::text = ANY ((ARRAY['CEK'::character varying, 'SENET'::character varying])::text[]))),
    CONSTRAINT chk_cek_senetler_tutar CHECK ((tutar > (0)::numeric)),
    CONSTRAINT chk_cek_senetler_vade CHECK ((vade_tarihi >= duzenleme_tarihi))
);


--
-- Name: cek_senetler_cek_senet_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cek_senetler_cek_senet_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cek_senetler_cek_senet_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cek_senetler_cek_senet_id_seq OWNED BY public.cek_senetler.cek_senet_id;


--
-- Name: depo_bolgeleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.depo_bolgeleri (
    bolge_id integer NOT NULL,
    depo_id integer NOT NULL,
    kod character varying(20) NOT NULL,
    bolge_tipi character varying(12) NOT NULL,
    CONSTRAINT chk_depo_bolgeleri_tip CHECK (((bolge_tipi)::text = ANY ((ARRAY['MAL_KABUL'::character varying, 'RAF'::character varying, 'TOPLAMA'::character varying, 'SOGUK'::character varying, 'TEHLIKELI'::character varying, 'SEVK'::character varying])::text[])))
);


--
-- Name: depo_bolgeleri_bolge_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.depo_bolgeleri_bolge_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: depo_bolgeleri_bolge_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.depo_bolgeleri_bolge_id_seq OWNED BY public.depo_bolgeleri.bolge_id;


--
-- Name: depo_lokasyonlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.depo_lokasyonlari (
    lokasyon_id integer NOT NULL,
    bolge_id integer NOT NULL,
    koridor character varying(5) NOT NULL,
    raf character varying(5) NOT NULL,
    kat character varying(5) NOT NULL,
    goz character varying(5) NOT NULL,
    barkod character varying(40) NOT NULL,
    aktif_mi boolean DEFAULT true NOT NULL
);


--
-- Name: depo_lokasyonlari_lokasyon_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.depo_lokasyonlari_lokasyon_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: depo_lokasyonlari_lokasyon_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.depo_lokasyonlari_lokasyon_id_seq OWNED BY public.depo_lokasyonlari.lokasyon_id;


--
-- Name: depo_transferleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.depo_transferleri (
    transfer_id integer NOT NULL,
    transfer_no character varying(30) NOT NULL,
    kaynak_depo_id integer NOT NULL,
    hedef_depo_id integer NOT NULL,
    talep_eden_id integer NOT NULL,
    onaylayan_id integer,
    durum character varying(10) NOT NULL,
    talep_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_depo_transferleri_durum CHECK (((durum)::text = ANY ((ARRAY['TALEP'::character varying, 'ONAY'::character varying, 'YOLDA'::character varying, 'TAMAM'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_depo_transferleri_kaynak_hedef CHECK ((kaynak_depo_id <> hedef_depo_id))
);


--
-- Name: depo_transferleri_transfer_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.depo_transferleri_transfer_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: depo_transferleri_transfer_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.depo_transferleri_transfer_id_seq OWNED BY public.depo_transferleri.transfer_id;


--
-- Name: depolar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.depolar (
    depo_id integer NOT NULL,
    sube_id integer NOT NULL,
    kod character varying(30) NOT NULL,
    ad character varying(100) NOT NULL,
    depo_tipi character varying(12) NOT NULL,
    min_sicaklik_c numeric(5,2),
    max_sicaklik_c numeric(5,2),
    CONSTRAINT chk_depolar_sicaklik CHECK (((min_sicaklik_c IS NULL) OR (max_sicaklik_c IS NULL) OR (min_sicaklik_c < max_sicaklik_c))),
    CONSTRAINT chk_depolar_tip CHECK (((depo_tipi)::text = ANY ((ARRAY['ANA'::character varying, 'SUBE'::character varying, 'SOGUK'::character varying, 'KARANTINA'::character varying, 'KONSINYE'::character varying, 'HURDA'::character varying])::text[])))
);


--
-- Name: depolar_depo_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.depolar_depo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: depolar_depo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.depolar_depo_id_seq OWNED BY public.depolar.depo_id;


--
-- Name: doviz_kurlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.doviz_kurlari (
    kur_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    kur_tarihi date NOT NULL,
    alis numeric(12,4) NOT NULL,
    satis numeric(12,4) NOT NULL,
    CONSTRAINT chk_doviz_kurlari_alis_pozitif CHECK ((alis > (0)::numeric)),
    CONSTRAINT chk_doviz_kurlari_satis_ge_alis CHECK ((satis >= alis))
);


--
-- Name: doviz_kurlari_kur_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.doviz_kurlari_kur_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: doviz_kurlari_kur_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.doviz_kurlari_kur_id_seq OWNED BY public.doviz_kurlari.kur_id;


--
-- Name: fatura_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fatura_detaylari (
    fatura_detay_id integer NOT NULL,
    fatura_id integer NOT NULL,
    irsaliye_detay_id integer,
    aciklama character varying(200),
    miktar numeric(14,3) NOT NULL,
    birim_fiyat numeric(15,2) NOT NULL,
    iskonto_orani numeric(5,2) DEFAULT 0 NOT NULL,
    kdv_orani numeric(5,2) NOT NULL,
    tevkifat_orani numeric(5,2) DEFAULT 0 NOT NULL,
    CONSTRAINT chk_fatura_detaylari_birim_fiyat CHECK ((birim_fiyat >= (0)::numeric)),
    CONSTRAINT chk_fatura_detaylari_iskonto_orani CHECK (((iskonto_orani >= (0)::numeric) AND (iskonto_orani <= (100)::numeric))),
    CONSTRAINT chk_fatura_detaylari_kaynak_tek CHECK ((num_nonnulls(irsaliye_detay_id, aciklama) = 1)),
    CONSTRAINT chk_fatura_detaylari_miktar CHECK ((miktar > (0)::numeric)),
    CONSTRAINT chk_fatura_detaylari_tevkifat_orani CHECK (((tevkifat_orani >= (0)::numeric) AND (tevkifat_orani <= (100)::numeric)))
);


--
-- Name: fatura_detaylari_fatura_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.fatura_detaylari_fatura_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: fatura_detaylari_fatura_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.fatura_detaylari_fatura_detay_id_seq OWNED BY public.fatura_detaylari.fatura_detay_id;


--
-- Name: faturalar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.faturalar (
    fatura_id integer NOT NULL,
    fatura_no character varying(30) NOT NULL,
    ettn uuid,
    fatura_tipi character varying(12) NOT NULL,
    senaryo character varying(10) NOT NULL,
    duzenleyen_isletme_id integer NOT NULL,
    alici_isletme_id integer NOT NULL,
    fatura_adres_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    kur_degeri numeric(12,4) DEFAULT 1 NOT NULL,
    kesim_tarihi date NOT NULL,
    vade_tarihi date NOT NULL,
    genel_toplam numeric(15,2) DEFAULT 0 NOT NULL,
    durum character varying(10) DEFAULT 'TASLAK'::character varying NOT NULL,
    CONSTRAINT chk_faturalar_durum CHECK (((durum)::text = ANY ((ARRAY['TASLAK'::character varying, 'ONAYLANDI'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_faturalar_kur CHECK ((kur_degeri > (0)::numeric)),
    CONSTRAINT chk_faturalar_senaryo CHECK (((senaryo)::text = ANY ((ARRAY['TEMEL'::character varying, 'TICARI'::character varying, 'E_ARSIV'::character varying, 'IHRACAT'::character varying])::text[]))),
    CONSTRAINT chk_faturalar_taraflar CHECK ((duzenleyen_isletme_id <> alici_isletme_id)),
    CONSTRAINT chk_faturalar_tip CHECK (((fatura_tipi)::text = ANY ((ARRAY['SATIS'::character varying, 'IADE'::character varying, 'FIYAT_FARKI'::character varying, 'KUR_FARKI'::character varying])::text[]))),
    CONSTRAINT chk_faturalar_vade CHECK ((vade_tarihi >= kesim_tarihi))
);


--
-- Name: faturalar_fatura_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.faturalar_fatura_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: faturalar_fatura_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.faturalar_fatura_id_seq OWNED BY public.faturalar.fatura_id;


--
-- Name: hareket_tipleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hareket_tipleri (
    hareket_tipi_id smallint NOT NULL,
    kod character varying(20) NOT NULL,
    ad character varying(60) NOT NULL,
    yon smallint NOT NULL,
    CONSTRAINT chk_hareket_tipleri_yon CHECK ((yon = ANY (ARRAY['-1'::integer, 1])))
);


--
-- Name: hareket_tipleri_hareket_tipi_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.hareket_tipleri_hareket_tipi_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: hareket_tipleri_hareket_tipi_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.hareket_tipleri_hareket_tipi_id_seq OWNED BY public.hareket_tipleri.hareket_tipi_id;


--
-- Name: ilceler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ilceler (
    ilce_id integer NOT NULL,
    il_id integer NOT NULL,
    ad character varying(80) NOT NULL
);


--
-- Name: ilceler_ilce_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ilceler_ilce_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ilceler_ilce_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ilceler_ilce_id_seq OWNED BY public.ilceler.ilce_id;


--
-- Name: iller; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.iller (
    il_id integer NOT NULL,
    ulke_id smallint NOT NULL,
    plaka_kodu character varying(5),
    ad character varying(80) NOT NULL
);


--
-- Name: iller_il_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.iller_il_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: iller_il_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.iller_il_id_seq OWNED BY public.iller.il_id;


--
-- Name: irsaliye_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.irsaliye_detaylari (
    irsaliye_detay_id integer NOT NULL,
    irsaliye_id integer NOT NULL,
    siparis_detay_id integer,
    varyant_id integer NOT NULL,
    lot_id integer,
    birim_id smallint NOT NULL,
    miktar numeric(14,3) NOT NULL,
    kaynak_lokasyon_id integer,
    hedef_lokasyon_id integer,
    teslim_alinan_miktar numeric(14,3),
    CONSTRAINT chk_irsaliye_detaylari_lokasyon CHECK ((num_nonnulls(kaynak_lokasyon_id, hedef_lokasyon_id) >= 1)),
    CONSTRAINT chk_irsaliye_detaylari_miktar CHECK ((miktar > (0)::numeric)),
    CONSTRAINT chk_irsaliye_detaylari_teslim CHECK (((teslim_alinan_miktar >= (0)::numeric) AND (teslim_alinan_miktar <= miktar)))
);


--
-- Name: irsaliye_detaylari_irsaliye_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.irsaliye_detaylari_irsaliye_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: irsaliye_detaylari_irsaliye_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.irsaliye_detaylari_irsaliye_detay_id_seq OWNED BY public.irsaliye_detaylari.irsaliye_detay_id;


--
-- Name: irsaliyeler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.irsaliyeler (
    irsaliye_id integer NOT NULL,
    irsaliye_no character varying(30) NOT NULL,
    ettn uuid,
    irsaliye_tipi character varying(5) NOT NULL,
    gonderen_isletme_id integer NOT NULL,
    alici_isletme_id integer NOT NULL,
    teslimat_adres_id integer NOT NULL,
    sevkiyat_id integer,
    sevk_tarihi timestamp with time zone NOT NULL,
    durum character varying(10) NOT NULL,
    CONSTRAINT chk_irsaliyeler_durum CHECK (((durum)::text = ANY ((ARRAY['TASLAK'::character varying, 'ONAYLANDI'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_irsaliyeler_gonderen_alici CHECK ((gonderen_isletme_id <> alici_isletme_id)),
    CONSTRAINT chk_irsaliyeler_tip CHECK (((irsaliye_tipi)::text = ANY ((ARRAY['SEVK'::character varying, 'IADE'::character varying])::text[])))
);


--
-- Name: irsaliyeler_irsaliye_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.irsaliyeler_irsaliye_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: irsaliyeler_irsaliye_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.irsaliyeler_irsaliye_id_seq OWNED BY public.irsaliyeler.irsaliye_id;


--
-- Name: isletme_subeleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.isletme_subeleri (
    sube_id integer NOT NULL,
    isletme_id integer NOT NULL,
    adres_id integer NOT NULL,
    sube_kodu character varying(20) NOT NULL,
    ad character varying(120) NOT NULL,
    merkez_mi boolean DEFAULT false NOT NULL
);


--
-- Name: isletme_subeleri_sube_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.isletme_subeleri_sube_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: isletme_subeleri_sube_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.isletme_subeleri_sube_id_seq OWNED BY public.isletme_subeleri.sube_id;


--
-- Name: isletmeler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.isletmeler (
    isletme_id integer NOT NULL,
    vergi_no character varying(11) NOT NULL,
    vergi_dairesi_id integer NOT NULL,
    isletme_tipi character varying(12) NOT NULL,
    mersis_no character(16),
    unvan character varying(200) NOT NULL,
    kisa_ad character varying(60),
    e_fatura_mukellefi_mi boolean DEFAULT false NOT NULL,
    platform_kullanicisi_mi boolean DEFAULT false NOT NULL,
    aktif_mi boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_isletmeler_tip CHECK (((isletme_tipi)::text = ANY ((ARRAY['ALICI'::character varying, 'SATICI'::character varying, 'HER_IKISI'::character varying, 'LOJISTIK'::character varying])::text[]))),
    CONSTRAINT chk_isletmeler_vergi_no CHECK (((vergi_no)::text ~ '^[0-9]{10,11}$'::text))
);


--
-- Name: isletmeler_isletme_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.isletmeler_isletme_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: isletmeler_isletme_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.isletmeler_isletme_id_seq OWNED BY public.isletmeler.isletme_id;


--
-- Name: kasalar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kasalar (
    kasa_id integer NOT NULL,
    sube_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    kod character varying(20) NOT NULL,
    ad character varying(80) NOT NULL,
    sorumlu_id integer
);


--
-- Name: kasalar_kasa_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kasalar_kasa_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kasalar_kasa_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kasalar_kasa_id_seq OWNED BY public.kasalar.kasa_id;


--
-- Name: kategoriler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kategoriler (
    kategori_id integer NOT NULL,
    ust_kategori_id integer,
    kod character varying(20) NOT NULL,
    ad character varying(100) NOT NULL,
    lot_zorunlu_mu boolean DEFAULT false NOT NULL,
    skt_zorunlu_mu boolean DEFAULT false NOT NULL,
    CONSTRAINT chk_kategoriler_kendi_ustu CHECK ((ust_kategori_id <> kategori_id))
);


--
-- Name: kategoriler_kategori_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kategoriler_kategori_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kategoriler_kategori_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kategoriler_kategori_id_seq OWNED BY public.kategoriler.kategori_id;


--
-- Name: kullanici_rolleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kullanici_rolleri (
    kullanici_id integer NOT NULL,
    rol_id smallint NOT NULL,
    atayan_id integer,
    atanma_tarihi timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: kullanicilar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.kullanicilar (
    kullanici_id integer NOT NULL,
    isletme_id integer NOT NULL,
    kullanici_adi character varying(50) NOT NULL,
    email character varying(120) NOT NULL,
    sifre_hash character varying(255) NOT NULL,
    ad character varying(60) NOT NULL,
    soyad character varying(60) NOT NULL,
    aktif_mi boolean DEFAULT true NOT NULL,
    son_giris timestamp with time zone
);


--
-- Name: kullanicilar_kullanici_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.kullanicilar_kullanici_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: kullanicilar_kullanici_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.kullanicilar_kullanici_id_seq OWNED BY public.kullanicilar.kullanici_id;


--
-- Name: markalar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.markalar (
    marka_id integer NOT NULL,
    kod character varying(30) NOT NULL,
    ad character varying(100) NOT NULL,
    mensei_ulke_id smallint
);


--
-- Name: markalar_marka_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.markalar_marka_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: markalar_marka_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.markalar_marka_id_seq OWNED BY public.markalar.marka_id;


--
-- Name: musteri_ozel_fiyatlar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.musteri_ozel_fiyatlar (
    ozel_fiyat_id integer NOT NULL,
    satici_isletme_id integer NOT NULL,
    alici_isletme_id integer NOT NULL,
    varyant_id integer NOT NULL,
    birim_id smallint NOT NULL,
    para_birimi_id smallint NOT NULL,
    ozel_fiyat numeric(15,2) NOT NULL,
    baslangic date NOT NULL,
    bitis date,
    CONSTRAINT chk_musteri_ozel_fiyatlar_fiyat CHECK ((ozel_fiyat > (0)::numeric)),
    CONSTRAINT chk_musteri_ozel_fiyatlar_satici_alici CHECK ((satici_isletme_id <> alici_isletme_id))
);


--
-- Name: musteri_ozel_fiyatlar_ozel_fiyat_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.musteri_ozel_fiyatlar_ozel_fiyat_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: musteri_ozel_fiyatlar_ozel_fiyat_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.musteri_ozel_fiyatlar_ozel_fiyat_id_seq OWNED BY public.musteri_ozel_fiyatlar.ozel_fiyat_id;


--
-- Name: stok_hareketleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stok_hareketleri (
    hareket_id bigint NOT NULL,
    hareket_tipi_id smallint NOT NULL,
    varyant_id integer NOT NULL,
    lokasyon_id integer NOT NULL,
    lot_id integer,
    miktar numeric(14,3) NOT NULL,
    birim_maliyet numeric(15,4),
    irsaliye_detay_id integer,
    transfer_detay_id integer,
    sayim_detay_id integer,
    kullanici_id integer NOT NULL,
    islem_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_stok_hareketleri_kaynak CHECK ((num_nonnulls(irsaliye_detay_id, transfer_detay_id, sayim_detay_id) = 1)),
    CONSTRAINT chk_stok_hareketleri_maliyet CHECK ((birim_maliyet >= (0)::numeric)),
    CONSTRAINT chk_stok_hareketleri_miktar CHECK ((miktar > (0)::numeric))
);


--
-- Name: urun_birim_donusumleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.urun_birim_donusumleri (
    donusum_id integer NOT NULL,
    urun_id integer NOT NULL,
    birim_id smallint NOT NULL,
    carpan numeric(12,4) NOT NULL,
    barkod character varying(20),
    agirlik_kg numeric(10,3),
    hacim_desi numeric(10,3),
    CONSTRAINT chk_urun_birim_donusumleri_carpan CHECK ((carpan > (0)::numeric))
);


--
-- Name: urun_varyantlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.urun_varyantlari (
    varyant_id integer NOT NULL,
    urun_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    sku character varying(50) NOT NULL,
    gtin character varying(14),
    varyant_adi character varying(150) NOT NULL,
    liste_fiyati numeric(15,2) NOT NULL,
    aktif_mi boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_urun_varyantlari_fiyat CHECK ((liste_fiyati >= (0)::numeric))
);


--
-- Name: urunler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.urunler (
    urun_id integer NOT NULL,
    tanimlayan_isletme_id integer NOT NULL,
    kategori_id integer NOT NULL,
    marka_id integer,
    temel_birim_id smallint NOT NULL,
    kdv_vergi_id smallint NOT NULL,
    urun_kodu character varying(40) NOT NULL,
    ad character varying(200) NOT NULL,
    gtip_kodu character varying(12),
    urun_tipi character varying(12) NOT NULL,
    aktif_mi boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_urunler_tip CHECK (((urun_tipi)::text = ANY ((ARRAY['TICARI'::character varying, 'HAMMADDE'::character varying, 'YARI_MAMUL'::character varying, 'MAMUL'::character varying, 'SET'::character varying])::text[])))
);


--
-- Name: vw_ortalama_maliyet; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_ortalama_maliyet AS
 SELECT s.isletme_id,
    h.varyant_id,
    v.sku,
    sum(h.miktar) AS giris_miktari,
    round((sum((h.miktar * h.birim_maliyet)) / sum(h.miktar)), 4) AS ortalama_maliyet
   FROM ((((((public.stok_hareketleri h
     JOIN public.hareket_tipleri t ON ((t.hareket_tipi_id = h.hareket_tipi_id)))
     JOIN public.urun_varyantlari v ON ((v.varyant_id = h.varyant_id)))
     JOIN public.depo_lokasyonlari l ON ((l.lokasyon_id = h.lokasyon_id)))
     JOIN public.depo_bolgeleri b ON ((b.bolge_id = l.bolge_id)))
     JOIN public.depolar d ON ((d.depo_id = b.depo_id)))
     JOIN public.isletme_subeleri s ON ((s.sube_id = d.sube_id)))
  WHERE ((t.yon = 1) AND ((t.kod)::text <> 'TRANSFER_GIRIS'::text) AND (h.birim_maliyet IS NOT NULL))
  GROUP BY s.isletme_id, h.varyant_id, v.sku;


--
-- Name: mv_satis_karlilik; Type: MATERIALIZED VIEW; Schema: public; Owner: -
--

CREATE MATERIALIZED VIEW public.mv_satis_karlilik AS
 WITH kalem AS (
         SELECT f.duzenleyen_isletme_id AS isletme_id,
            (date_trunc('month'::text, (f.kesim_tarihi)::timestamp with time zone))::date AS ay,
            u.kategori_id,
            u.marka_id,
            round((((fd.miktar * fd.birim_fiyat) * ((1)::numeric - (fd.iskonto_orani / (100)::numeric))) * f.kur_degeri), 2) AS satis,
            round(((fd.miktar *
                CASE
                    WHEN (i.birim_id = u.temel_birim_id) THEN (1)::numeric
                    ELSE bd.carpan
                END) * m.ortalama_maliyet), 2) AS maliyet
           FROM ((((((public.faturalar f
             JOIN public.fatura_detaylari fd ON ((fd.fatura_id = f.fatura_id)))
             JOIN public.irsaliye_detaylari i ON ((i.irsaliye_detay_id = fd.irsaliye_detay_id)))
             JOIN public.urun_varyantlari v ON ((v.varyant_id = i.varyant_id)))
             JOIN public.urunler u ON ((u.urun_id = v.urun_id)))
             LEFT JOIN public.urun_birim_donusumleri bd ON (((bd.urun_id = u.urun_id) AND (bd.birim_id = i.birim_id))))
             LEFT JOIN public.vw_ortalama_maliyet m ON (((m.isletme_id = f.duzenleyen_isletme_id) AND (m.varyant_id = i.varyant_id))))
          WHERE (((f.durum)::text = 'ONAYLANDI'::text) AND ((f.fatura_tipi)::text = 'SATIS'::text))
        )
 SELECT k.isletme_id,
    k.ay,
    k.kategori_id,
    kt.ad AS kategori,
    k.marka_id,
    mr.ad AS marka,
    sum(k.satis) AS satis_tutari,
        CASE
            WHEN (count(k.maliyet) = count(*)) THEN sum(k.maliyet)
            ELSE NULL::numeric
        END AS maliyet_tutari,
        CASE
            WHEN (count(k.maliyet) = count(*)) THEN (sum(k.satis) - sum(k.maliyet))
            ELSE NULL::numeric
        END AS brut_kar
   FROM ((kalem k
     JOIN public.kategoriler kt ON ((kt.kategori_id = k.kategori_id)))
     LEFT JOIN public.markalar mr ON ((mr.marka_id = k.marka_id)))
  GROUP BY k.isletme_id, k.ay, k.kategori_id, kt.ad, k.marka_id, mr.ad
  WITH NO DATA;


--
-- Name: odeme_kapatmalari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.odeme_kapatmalari (
    odeme_id integer NOT NULL,
    fatura_id integer NOT NULL,
    tutar numeric(15,2) NOT NULL,
    CONSTRAINT chk_odeme_kapatmalari_tutar CHECK ((tutar > (0)::numeric))
);


--
-- Name: odeme_yontemleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.odeme_yontemleri (
    yontem_id smallint NOT NULL,
    kod character varying(20) NOT NULL,
    ad character varying(60) NOT NULL,
    cek_senet_gerektirir_mi boolean DEFAULT false NOT NULL,
    valor_gun smallint DEFAULT 0 NOT NULL,
    CONSTRAINT chk_odeme_yontemleri_valor CHECK ((valor_gun >= 0))
);


--
-- Name: odeme_yontemleri_yontem_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.odeme_yontemleri_yontem_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: odeme_yontemleri_yontem_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.odeme_yontemleri_yontem_id_seq OWNED BY public.odeme_yontemleri.yontem_id;


--
-- Name: odemeler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.odemeler (
    odeme_id integer NOT NULL,
    odeme_no character varying(30) NOT NULL,
    odeyen_isletme_id integer NOT NULL,
    alan_isletme_id integer NOT NULL,
    yontem_id smallint NOT NULL,
    para_birimi_id smallint NOT NULL,
    kur_degeri numeric(12,4) DEFAULT 1 NOT NULL,
    tutar numeric(15,2) NOT NULL,
    odeme_tarihi date NOT NULL,
    dekont_no character varying(50),
    cek_senet_id integer,
    odeyen_kasa_id integer,
    odeyen_banka_hesap_id integer,
    alan_kasa_id integer,
    alan_banka_hesap_id integer,
    durum character varying(10) DEFAULT 'ONAYLANDI'::character varying NOT NULL,
    CONSTRAINT chk_odemeler_alan_kaynak CHECK ((num_nonnulls(alan_kasa_id, alan_banka_hesap_id) <= 1)),
    CONSTRAINT chk_odemeler_durum CHECK (((durum)::text = ANY ((ARRAY['ONAYLANDI'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_odemeler_kur CHECK ((kur_degeri > (0)::numeric)),
    CONSTRAINT chk_odemeler_odeyen_kaynak CHECK ((num_nonnulls(odeyen_kasa_id, odeyen_banka_hesap_id) <= 1)),
    CONSTRAINT chk_odemeler_taraflar CHECK ((odeyen_isletme_id <> alan_isletme_id)),
    CONSTRAINT chk_odemeler_tutar CHECK ((tutar > (0)::numeric))
);


--
-- Name: odemeler_odeme_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.odemeler_odeme_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: odemeler_odeme_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.odemeler_odeme_id_seq OWNED BY public.odemeler.odeme_id;


--
-- Name: para_birimleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.para_birimleri (
    para_birimi_id smallint NOT NULL,
    kod_iso character(3) NOT NULL,
    ad character varying(40) NOT NULL,
    sembol character varying(5) NOT NULL
);


--
-- Name: para_birimleri_para_birimi_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.para_birimleri_para_birimi_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: para_birimleri_para_birimi_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.para_birimleri_para_birimi_id_seq OWNED BY public.para_birimleri.para_birimi_id;


--
-- Name: parti_lotlar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.parti_lotlar (
    lot_id integer NOT NULL,
    varyant_id integer NOT NULL,
    tedarikci_isletme_id integer,
    lot_no character varying(50) NOT NULL,
    uretim_tarihi date,
    son_kullanma_tarihi date,
    kalite_durumu character varying(10) DEFAULT 'KARANTINA'::character varying NOT NULL,
    CONSTRAINT chk_parti_lotlar_kalite CHECK (((kalite_durumu)::text = ANY ((ARRAY['KARANTINA'::character varying, 'ONAYLI'::character varying, 'RED'::character varying])::text[]))),
    CONSTRAINT chk_parti_lotlar_tarih CHECK (((son_kullanma_tarihi IS NULL) OR (uretim_tarihi IS NULL) OR (son_kullanma_tarihi > uretim_tarihi)))
);


--
-- Name: parti_lotlar_lot_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.parti_lotlar_lot_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: parti_lotlar_lot_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.parti_lotlar_lot_id_seq OWNED BY public.parti_lotlar.lot_id;


--
-- Name: roller; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.roller (
    rol_id smallint NOT NULL,
    kod character varying(30) NOT NULL,
    ad character varying(60) NOT NULL
);


--
-- Name: roller_rol_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.roller_rol_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: roller_rol_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.roller_rol_id_seq OWNED BY public.roller.rol_id;


--
-- Name: sevkiyatlar; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sevkiyatlar (
    sevkiyat_id integer NOT NULL,
    tasiyici_isletme_id integer NOT NULL,
    plaka character varying(12),
    sofor_ad_soyad character varying(120),
    takip_no character varying(50),
    cikis_tarihi timestamp with time zone,
    teslim_tarihi timestamp with time zone,
    teslim_alan character varying(100),
    navlun_tutari numeric(12,2) DEFAULT 0 NOT NULL,
    durum character varying(10) NOT NULL,
    CONSTRAINT chk_sevkiyatlar_durum CHECK (((durum)::text = ANY ((ARRAY['PLANLANDI'::character varying, 'YOLDA'::character varying, 'TESLIM'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_sevkiyatlar_navlun CHECK ((navlun_tutari >= (0)::numeric)),
    CONSTRAINT chk_sevkiyatlar_tarih CHECK (((teslim_tarihi IS NULL) OR (teslim_tarihi >= cikis_tarihi)))
);


--
-- Name: sevkiyatlar_sevkiyat_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sevkiyatlar_sevkiyat_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: sevkiyatlar_sevkiyat_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sevkiyatlar_sevkiyat_id_seq OWNED BY public.sevkiyatlar.sevkiyat_id;


--
-- Name: siparis_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.siparis_detaylari (
    siparis_detay_id integer NOT NULL,
    siparis_id integer NOT NULL,
    varyant_id integer NOT NULL,
    birim_id smallint NOT NULL,
    miktar numeric(14,3) NOT NULL,
    birim_fiyat numeric(15,2) NOT NULL,
    iskonto_orani numeric(5,2) DEFAULT 0 NOT NULL,
    kdv_orani numeric(5,2) NOT NULL,
    mal_fazlasi_mi boolean DEFAULT false NOT NULL,
    CONSTRAINT chk_siparis_detaylari_fiyat CHECK ((birim_fiyat >= (0)::numeric)),
    CONSTRAINT chk_siparis_detaylari_iskonto CHECK (((iskonto_orani >= (0)::numeric) AND (iskonto_orani <= (100)::numeric))),
    CONSTRAINT chk_siparis_detaylari_miktar CHECK ((miktar > (0)::numeric))
);


--
-- Name: siparis_detaylari_siparis_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.siparis_detaylari_siparis_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: siparis_detaylari_siparis_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.siparis_detaylari_siparis_detay_id_seq OWNED BY public.siparis_detaylari.siparis_detay_id;


--
-- Name: siparis_durum_tarihcesi; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.siparis_durum_tarihcesi (
    tarihce_id bigint NOT NULL,
    siparis_id integer NOT NULL,
    eski_durum_id smallint,
    yeni_durum_id smallint NOT NULL,
    kullanici_id integer NOT NULL,
    degisim_tarihi timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: siparis_durum_tarihcesi_tarihce_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.siparis_durum_tarihcesi_tarihce_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: siparis_durum_tarihcesi_tarihce_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.siparis_durum_tarihcesi_tarihce_id_seq OWNED BY public.siparis_durum_tarihcesi.tarihce_id;


--
-- Name: siparis_durumlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.siparis_durumlari (
    durum_id smallint NOT NULL,
    kod character varying(20) NOT NULL,
    ad character varying(60) NOT NULL,
    sira_no smallint NOT NULL,
    stok_rezerve_eder_mi boolean DEFAULT false NOT NULL,
    iptal_edilebilir_mi boolean DEFAULT true NOT NULL
);


--
-- Name: siparis_durumlari_durum_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.siparis_durumlari_durum_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: siparis_durumlari_durum_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.siparis_durumlari_durum_id_seq OWNED BY public.siparis_durumlari.durum_id;


--
-- Name: siparisler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.siparisler (
    siparis_id integer NOT NULL,
    siparis_no character varying(30) NOT NULL,
    alici_isletme_id integer NOT NULL,
    satici_isletme_id integer NOT NULL,
    teklif_id integer,
    teslimat_adres_id integer NOT NULL,
    fatura_adres_id integer NOT NULL,
    durum_id smallint NOT NULL,
    para_birimi_id smallint NOT NULL,
    kur_degeri numeric(12,4) DEFAULT 1 NOT NULL,
    siparis_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    genel_toplam numeric(15,2) DEFAULT 0 NOT NULL,
    olusturan_id integer NOT NULL,
    CONSTRAINT chk_siparisler_alici_satici CHECK ((alici_isletme_id <> satici_isletme_id)),
    CONSTRAINT chk_siparisler_kur CHECK ((kur_degeri > (0)::numeric))
);


--
-- Name: siparisler_siparis_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.siparisler_siparis_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: siparisler_siparis_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.siparisler_siparis_id_seq OWNED BY public.siparisler.siparis_id;


--
-- Name: sistem_loglari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sistem_loglari (
    log_id bigint NOT NULL,
    kullanici_id integer,
    tablo_adi character varying(60) NOT NULL,
    kayit_id bigint NOT NULL,
    islem character varying(6) NOT NULL,
    eski_veri jsonb,
    yeni_veri jsonb,
    islem_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_sistem_loglari_islem CHECK (((islem)::text = ANY ((ARRAY['INSERT'::character varying, 'UPDATE'::character varying, 'DELETE'::character varying])::text[])))
);


--
-- Name: sistem_loglari_log_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sistem_loglari_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: sistem_loglari_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sistem_loglari_log_id_seq OWNED BY public.sistem_loglari.log_id;


--
-- Name: stok_bakiyeleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stok_bakiyeleri (
    stok_id bigint NOT NULL,
    varyant_id integer NOT NULL,
    lokasyon_id integer NOT NULL,
    lot_id integer,
    fiziksel_miktar numeric(14,3) DEFAULT 0 NOT NULL,
    rezerve_miktar numeric(14,3) DEFAULT 0 NOT NULL,
    kullanilabilir_miktar numeric(14,3) GENERATED ALWAYS AS ((fiziksel_miktar - rezerve_miktar)) STORED,
    CONSTRAINT chk_stok_bakiyeleri_fiziksel CHECK ((fiziksel_miktar >= (0)::numeric)),
    CONSTRAINT chk_stok_bakiyeleri_rezerve CHECK ((rezerve_miktar >= (0)::numeric)),
    CONSTRAINT chk_stok_bakiyeleri_rezerve_fiziksel CHECK ((rezerve_miktar <= fiziksel_miktar))
);


--
-- Name: stok_bakiyeleri_stok_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stok_bakiyeleri_stok_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stok_bakiyeleri_stok_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stok_bakiyeleri_stok_id_seq OWNED BY public.stok_bakiyeleri.stok_id;


--
-- Name: stok_hareketleri_hareket_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stok_hareketleri_hareket_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stok_hareketleri_hareket_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stok_hareketleri_hareket_id_seq OWNED BY public.stok_hareketleri.hareket_id;


--
-- Name: stok_rezervasyonlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stok_rezervasyonlari (
    rezervasyon_id bigint NOT NULL,
    siparis_detay_id integer NOT NULL,
    lokasyon_id integer NOT NULL,
    lot_id integer,
    miktar numeric(14,3) NOT NULL,
    durum character varying(10) DEFAULT 'AKTIF'::character varying NOT NULL,
    olusturma_tarihi timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_stok_rezervasyonlari_durum CHECK (((durum)::text = ANY ((ARRAY['AKTIF'::character varying, 'SEVK'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_stok_rezervasyonlari_miktar CHECK ((miktar > (0)::numeric))
);


--
-- Name: stok_rezervasyonlari_rezervasyon_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stok_rezervasyonlari_rezervasyon_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stok_rezervasyonlari_rezervasyon_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stok_rezervasyonlari_rezervasyon_id_seq OWNED BY public.stok_rezervasyonlari.rezervasyon_id;


--
-- Name: stok_sayim_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stok_sayim_detaylari (
    sayim_detay_id integer NOT NULL,
    sayim_id integer NOT NULL,
    lokasyon_id integer NOT NULL,
    varyant_id integer NOT NULL,
    lot_id integer,
    sistem_miktari numeric(14,3) NOT NULL,
    sayilan_miktar numeric(14,3) NOT NULL,
    fark numeric(14,3) GENERATED ALWAYS AS ((sayilan_miktar - sistem_miktari)) STORED,
    CONSTRAINT chk_stok_sayim_detaylari_sayilan CHECK ((sayilan_miktar >= (0)::numeric))
);


--
-- Name: stok_sayim_detaylari_sayim_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stok_sayim_detaylari_sayim_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stok_sayim_detaylari_sayim_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stok_sayim_detaylari_sayim_detay_id_seq OWNED BY public.stok_sayim_detaylari.sayim_detay_id;


--
-- Name: stok_sayimlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stok_sayimlari (
    sayim_id integer NOT NULL,
    sayim_no character varying(30) NOT NULL,
    depo_id integer NOT NULL,
    sayim_tipi character varying(10) NOT NULL,
    sorumlu_id integer NOT NULL,
    baslangic timestamp with time zone NOT NULL,
    durum character varying(10) NOT NULL,
    CONSTRAINT chk_stok_sayimlari_durum CHECK (((durum)::text = ANY ((ARRAY['ACIK'::character varying, 'ONAYLANDI'::character varying, 'IPTAL'::character varying])::text[]))),
    CONSTRAINT chk_stok_sayimlari_tip CHECK (((sayim_tipi)::text = ANY ((ARRAY['ACILIS'::character varying, 'GENEL'::character varying, 'ROTASYON'::character varying, 'SPOT'::character varying])::text[])))
);


--
-- Name: stok_sayimlari_sayim_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stok_sayimlari_sayim_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stok_sayimlari_sayim_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stok_sayimlari_sayim_id_seq OWNED BY public.stok_sayimlari.sayim_id;


--
-- Name: teklif_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.teklif_detaylari (
    teklif_detay_id integer NOT NULL,
    teklif_id integer NOT NULL,
    varyant_id integer NOT NULL,
    birim_id smallint NOT NULL,
    miktar numeric(14,3) NOT NULL,
    birim_fiyat numeric(15,2) NOT NULL,
    iskonto_orani numeric(5,2) DEFAULT 0 NOT NULL,
    kdv_orani numeric(5,2) NOT NULL,
    teslim_suresi_gun smallint,
    CONSTRAINT chk_teklif_detaylari_fiyat CHECK ((birim_fiyat >= (0)::numeric)),
    CONSTRAINT chk_teklif_detaylari_iskonto CHECK (((iskonto_orani >= (0)::numeric) AND (iskonto_orani <= (100)::numeric))),
    CONSTRAINT chk_teklif_detaylari_miktar CHECK ((miktar > (0)::numeric)),
    CONSTRAINT chk_teklif_detaylari_teslim CHECK ((teslim_suresi_gun >= 0))
);


--
-- Name: teklif_detaylari_teklif_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.teklif_detaylari_teklif_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: teklif_detaylari_teklif_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.teklif_detaylari_teklif_detay_id_seq OWNED BY public.teklif_detaylari.teklif_detay_id;


--
-- Name: teklifler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.teklifler (
    teklif_id integer NOT NULL,
    alici_isletme_id integer NOT NULL,
    satici_isletme_id integer NOT NULL,
    para_birimi_id smallint NOT NULL,
    teklif_no character varying(30) NOT NULL,
    revizyon_no smallint DEFAULT 1 NOT NULL,
    kur_degeri numeric(12,4) DEFAULT 1 NOT NULL,
    gecerlilik_bitis date NOT NULL,
    odeme_vadesi_gun smallint DEFAULT 0 NOT NULL,
    genel_toplam numeric(15,2) DEFAULT 0 NOT NULL,
    durum character varying(10) NOT NULL,
    CONSTRAINT chk_teklifler_alici_satici CHECK ((alici_isletme_id <> satici_isletme_id)),
    CONSTRAINT chk_teklifler_durum CHECK (((durum)::text = ANY ((ARRAY['TASLAK'::character varying, 'GONDERILDI'::character varying, 'KABUL'::character varying, 'RED'::character varying, 'SIPARIS'::character varying])::text[]))),
    CONSTRAINT chk_teklifler_kur CHECK ((kur_degeri > (0)::numeric)),
    CONSTRAINT chk_teklifler_vade CHECK ((odeme_vadesi_gun >= 0))
);


--
-- Name: teklifler_teklif_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.teklifler_teklif_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: teklifler_teklif_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.teklifler_teklif_id_seq OWNED BY public.teklifler.teklif_id;


--
-- Name: transfer_detaylari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.transfer_detaylari (
    transfer_detay_id integer NOT NULL,
    transfer_id integer NOT NULL,
    varyant_id integer NOT NULL,
    lot_id integer,
    kaynak_lokasyon_id integer NOT NULL,
    hedef_lokasyon_id integer,
    gonderilen_miktar numeric(14,3) NOT NULL,
    teslim_alinan_miktar numeric(14,3),
    CONSTRAINT chk_transfer_detaylari_gonderilen CHECK ((gonderilen_miktar > (0)::numeric)),
    CONSTRAINT chk_transfer_detaylari_teslim CHECK (((teslim_alinan_miktar >= (0)::numeric) AND (teslim_alinan_miktar <= gonderilen_miktar)))
);


--
-- Name: transfer_detaylari_transfer_detay_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.transfer_detaylari_transfer_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: transfer_detaylari_transfer_detay_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.transfer_detaylari_transfer_detay_id_seq OWNED BY public.transfer_detaylari.transfer_detay_id;


--
-- Name: ulkeler; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ulkeler (
    ulke_id smallint NOT NULL,
    iso_kodu character(2) NOT NULL,
    ad character varying(80) NOT NULL,
    varsayilan_pb_id smallint
);


--
-- Name: ulkeler_ulke_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ulkeler_ulke_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ulkeler_ulke_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ulkeler_ulke_id_seq OWNED BY public.ulkeler.ulke_id;


--
-- Name: urun_birim_donusumleri_donusum_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.urun_birim_donusumleri_donusum_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: urun_birim_donusumleri_donusum_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.urun_birim_donusumleri_donusum_id_seq OWNED BY public.urun_birim_donusumleri.donusum_id;


--
-- Name: urun_fiyat_gecmisi; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.urun_fiyat_gecmisi (
    gecmis_id bigint NOT NULL,
    varyant_id integer NOT NULL,
    eski_fiyat numeric(15,2) NOT NULL,
    yeni_fiyat numeric(15,2) NOT NULL,
    degistiren_id integer,
    degisim_tarihi timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: urun_fiyat_gecmisi_gecmis_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.urun_fiyat_gecmisi_gecmis_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: urun_fiyat_gecmisi_gecmis_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.urun_fiyat_gecmisi_gecmis_id_seq OWNED BY public.urun_fiyat_gecmisi.gecmis_id;


--
-- Name: urun_varyantlari_varyant_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.urun_varyantlari_varyant_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: urun_varyantlari_varyant_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.urun_varyantlari_varyant_id_seq OWNED BY public.urun_varyantlari.varyant_id;


--
-- Name: urunler_urun_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.urunler_urun_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: urunler_urun_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.urunler_urun_id_seq OWNED BY public.urunler.urun_id;


--
-- Name: vergi_daireleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vergi_daireleri (
    vergi_dairesi_id integer NOT NULL,
    il_id integer NOT NULL,
    daire_kodu character varying(10) NOT NULL,
    ad character varying(100) NOT NULL
);


--
-- Name: vergi_daireleri_vergi_dairesi_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.vergi_daireleri_vergi_dairesi_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: vergi_daireleri_vergi_dairesi_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.vergi_daireleri_vergi_dairesi_id_seq OWNED BY public.vergi_daireleri.vergi_dairesi_id;


--
-- Name: vergi_oran_donemleri; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vergi_oran_donemleri (
    donem_id integer NOT NULL,
    vergi_id smallint NOT NULL,
    oran_yuzde numeric(5,2) NOT NULL,
    baslangic date NOT NULL,
    bitis date,
    CONSTRAINT chk_vergi_oran_donemleri_oran CHECK (((oran_yuzde >= (0)::numeric) AND (oran_yuzde <= (100)::numeric))),
    CONSTRAINT chk_vergi_oran_donemleri_tarih CHECK (((bitis IS NULL) OR (bitis >= baslangic)))
);


--
-- Name: vergi_oran_donemleri_donem_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.vergi_oran_donemleri_donem_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: vergi_oran_donemleri_donem_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.vergi_oran_donemleri_donem_id_seq OWNED BY public.vergi_oran_donemleri.donem_id;


--
-- Name: vergi_tanimlari; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vergi_tanimlari (
    vergi_id smallint NOT NULL,
    vergi_tipi character varying(10) NOT NULL,
    kod character varying(20) NOT NULL,
    ad character varying(80) NOT NULL,
    CONSTRAINT chk_vergi_tanimlari_tip CHECK (((vergi_tipi)::text = ANY ((ARRAY['KDV'::character varying, 'TEVKIFAT'::character varying])::text[])))
);


--
-- Name: vergi_tanimlari_vergi_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.vergi_tanimlari_vergi_id_seq
    AS smallint
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: vergi_tanimlari_vergi_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.vergi_tanimlari_vergi_id_seq OWNED BY public.vergi_tanimlari.vergi_id;


--
-- Name: vw_cari_bakiye; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_cari_bakiye AS
 SELECT alacakli_isletme_id,
    borclu_isletme_id,
    para_birimi_id,
    sum(borc_tutari) AS toplam_borc,
    sum(alacak_tutari) AS toplam_alacak,
    sum((borc_tutari - alacak_tutari)) AS bakiye
   FROM public.cari_hareketler ch
  GROUP BY alacakli_isletme_id, borclu_isletme_id, para_birimi_id;


--
-- Name: vw_cari_risk_durumu; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_cari_risk_durumu AS
 SELECT rl.risk_id,
    rl.alacakli_isletme_id,
    rl.borclu_isletme_id,
    rl.para_birimi_id,
    rl.acik_hesap_limiti,
    rl.cek_senet_limiti,
    rl.toplam_limit,
    rl.siparis_engelle_mi,
    COALESCE(cb.bakiye, 0.00) AS mevcut_bakiye,
    (rl.toplam_limit - COALESCE(cb.bakiye, 0.00)) AS kalan_limit,
    (COALESCE(cb.bakiye, 0.00) > rl.toplam_limit) AS limit_asildi_mi
   FROM (public.cari_risk_limitleri rl
     LEFT JOIN public.vw_cari_bakiye cb ON (((cb.alacakli_isletme_id = rl.alacakli_isletme_id) AND (cb.borclu_isletme_id = rl.borclu_isletme_id) AND (cb.para_birimi_id = rl.para_birimi_id))));


--
-- Name: vw_cari_yaslandirma; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_cari_yaslandirma AS
 SELECT alacakli_isletme_id,
    borclu_isletme_id,
    para_birimi_id,
    COALESCE(sum(
        CASE
            WHEN ((vade_tarihi IS NULL) OR (vade_tarihi >= CURRENT_DATE)) THEN (borc_tutari - alacak_tutari)
            ELSE (0)::numeric
        END), 0.00) AS vadesi_gelmemis,
    COALESCE(sum(
        CASE
            WHEN ((vade_tarihi < CURRENT_DATE) AND (((CURRENT_DATE - vade_tarihi) >= 1) AND ((CURRENT_DATE - vade_tarihi) <= 30))) THEN (borc_tutari - alacak_tutari)
            ELSE (0)::numeric
        END), 0.00) AS gecikme_1_30_gun,
    COALESCE(sum(
        CASE
            WHEN ((vade_tarihi < CURRENT_DATE) AND (((CURRENT_DATE - vade_tarihi) >= 31) AND ((CURRENT_DATE - vade_tarihi) <= 60))) THEN (borc_tutari - alacak_tutari)
            ELSE (0)::numeric
        END), 0.00) AS gecikme_31_60_gun,
    COALESCE(sum(
        CASE
            WHEN ((vade_tarihi < CURRENT_DATE) AND (((CURRENT_DATE - vade_tarihi) >= 61) AND ((CURRENT_DATE - vade_tarihi) <= 90))) THEN (borc_tutari - alacak_tutari)
            ELSE (0)::numeric
        END), 0.00) AS gecikme_61_90_gun,
    COALESCE(sum(
        CASE
            WHEN ((vade_tarihi < CURRENT_DATE) AND ((CURRENT_DATE - vade_tarihi) > 90)) THEN (borc_tutari - alacak_tutari)
            ELSE (0)::numeric
        END), 0.00) AS gecikme_90_ustu,
    COALESCE(sum((borc_tutari - alacak_tutari)), 0.00) AS toplam_bakiye
   FROM public.cari_hareketler ch
  GROUP BY alacakli_isletme_id, borclu_isletme_id, para_birimi_id;


--
-- Name: vw_cek_senet_portfoy; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_cek_senet_portfoy AS
 SELECT alacakli_isletme_id,
    evrak_tipi,
    para_birimi_id,
    durum,
    count(*) AS evrak_adedi,
    sum(tutar) AS toplam_tutar,
    min(vade_tarihi) AS en_yakin_vade,
    max(vade_tarihi) AS en_uzak_vade
   FROM public.cek_senetler cs
  WHERE ((durum)::text = ANY ((ARRAY['PORTFOYDE'::character varying, 'TAHSILDE'::character varying])::text[]))
  GROUP BY alacakli_isletme_id, evrak_tipi, para_birimi_id, durum;


--
-- Name: vw_depo_stok; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_depo_stok AS
 SELECT s.isletme_id,
    d.depo_id,
    d.kod AS depo_kodu,
    d.ad AS depo_adi,
    v.varyant_id,
    v.sku,
    u.ad AS urun_adi,
    v.varyant_adi,
    brm.kod AS birim_kodu,
    sum(sb.fiziksel_miktar) AS fiziksel_miktar,
    sum(sb.rezerve_miktar) AS rezerve_miktar,
    sum(sb.kullanilabilir_miktar) AS kullanilabilir_miktar
   FROM (((((((public.stok_bakiyeleri sb
     JOIN public.depo_lokasyonlari l ON ((l.lokasyon_id = sb.lokasyon_id)))
     JOIN public.depo_bolgeleri b ON ((b.bolge_id = l.bolge_id)))
     JOIN public.depolar d ON ((d.depo_id = b.depo_id)))
     JOIN public.isletme_subeleri s ON ((s.sube_id = d.sube_id)))
     JOIN public.urun_varyantlari v ON ((v.varyant_id = sb.varyant_id)))
     JOIN public.urunler u ON ((u.urun_id = v.urun_id)))
     JOIN public.birimler brm ON ((brm.birim_id = u.temel_birim_id)))
  GROUP BY s.isletme_id, d.depo_id, d.kod, d.ad, v.varyant_id, v.sku, u.ad, v.varyant_adi, brm.kod;


--
-- Name: vw_fatura_odeme_durumu; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_fatura_odeme_durumu AS
 SELECT f.fatura_id,
    f.fatura_no,
    f.fatura_tipi,
    f.duzenleyen_isletme_id,
    f.alici_isletme_id,
    f.para_birimi_id,
    f.kesim_tarihi,
    f.vade_tarihi,
    f.durum AS fatura_durumu,
    f.genel_toplam,
    COALESCE(sum(
        CASE
            WHEN ((o.durum)::text = 'ONAYLANDI'::text) THEN ok.tutar
            ELSE (0)::numeric
        END), 0.00) AS odenen_tutar,
    (f.genel_toplam - COALESCE(sum(
        CASE
            WHEN ((o.durum)::text = 'ONAYLANDI'::text) THEN ok.tutar
            ELSE (0)::numeric
        END), 0.00)) AS kalan_tutar,
        CASE
            WHEN ((f.durum)::text = 'IPTAL'::text) THEN 'IPTAL'::text
            WHEN ((COALESCE(sum(
            CASE
                WHEN ((o.durum)::text = 'ONAYLANDI'::text) THEN ok.tutar
                ELSE (0)::numeric
            END), 0.00) >= f.genel_toplam) AND (f.genel_toplam > (0)::numeric)) THEN 'KAPALI'::text
            WHEN ((f.vade_tarihi < CURRENT_DATE) AND ((f.genel_toplam - COALESCE(sum(
            CASE
                WHEN ((o.durum)::text = 'ONAYLANDI'::text) THEN ok.tutar
                ELSE (0)::numeric
            END), 0.00)) > (0)::numeric)) THEN 'GECIKTI'::text
            WHEN (COALESCE(sum(
            CASE
                WHEN ((o.durum)::text = 'ONAYLANDI'::text) THEN ok.tutar
                ELSE (0)::numeric
            END), 0.00) > (0)::numeric) THEN 'KISMI'::text
            ELSE 'ACIK'::text
        END AS odeme_durumu
   FROM ((public.faturalar f
     LEFT JOIN public.odeme_kapatmalari ok ON ((ok.fatura_id = f.fatura_id)))
     LEFT JOIN public.odemeler o ON ((o.odeme_id = ok.odeme_id)))
  GROUP BY f.fatura_id, f.fatura_no, f.fatura_tipi, f.duzenleyen_isletme_id, f.alici_isletme_id, f.para_birimi_id, f.kesim_tarihi, f.vade_tarihi, f.durum, f.genel_toplam;


--
-- Name: vw_fefo_envanter; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_fefo_envanter AS
 SELECT sb.stok_id,
    s.isletme_id,
    d.depo_id,
    d.kod AS depo_kodu,
    sb.lokasyon_id,
    l.barkod AS lokasyon_barkod,
    sb.varyant_id,
    v.sku,
    pl.lot_id,
    pl.lot_no,
    pl.son_kullanma_tarihi,
    pl.kalite_durumu,
    sb.fiziksel_miktar,
    sb.rezerve_miktar,
    sb.kullanilabilir_miktar
   FROM ((((((public.stok_bakiyeleri sb
     JOIN public.parti_lotlar pl ON ((pl.lot_id = sb.lot_id)))
     JOIN public.depo_lokasyonlari l ON ((l.lokasyon_id = sb.lokasyon_id)))
     JOIN public.depo_bolgeleri b ON ((b.bolge_id = l.bolge_id)))
     JOIN public.depolar d ON ((d.depo_id = b.depo_id)))
     JOIN public.isletme_subeleri s ON ((s.sube_id = d.sube_id)))
     JOIN public.urun_varyantlari v ON ((v.varyant_id = sb.varyant_id)))
  WHERE ((sb.kullanilabilir_miktar > (0)::numeric) AND ((pl.kalite_durumu)::text = 'ONAYLI'::text) AND ((pl.son_kullanma_tarihi IS NULL) OR (pl.son_kullanma_tarihi >= CURRENT_DATE)))
  ORDER BY pl.son_kullanma_tarihi, pl.lot_id;


--
-- Name: vw_kasa_banka_bakiye; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_kasa_banka_bakiye AS
 SELECT 'KASA'::character varying(10) AS hesap_kaynagi,
    k.kasa_id AS hesap_id,
    (((k.kod)::text || ' - '::text) || (k.ad)::text) AS hesap_tanimi,
    k.para_birimi_id,
    COALESCE(sum(
        CASE
            WHEN (o.alan_kasa_id = k.kasa_id) THEN o.tutar
            ELSE (0)::numeric
        END), 0.00) AS toplam_giris,
    COALESCE(sum(
        CASE
            WHEN (o.odeyen_kasa_id = k.kasa_id) THEN o.tutar
            ELSE (0)::numeric
        END), 0.00) AS toplam_cikis,
    COALESCE(sum(
        CASE
            WHEN (o.alan_kasa_id = k.kasa_id) THEN o.tutar
            WHEN (o.odeyen_kasa_id = k.kasa_id) THEN (- o.tutar)
            ELSE (0)::numeric
        END), 0.00) AS bakiye
   FROM (public.kasalar k
     LEFT JOIN public.odemeler o ON ((((o.durum)::text = 'ONAYLANDI'::text) AND ((o.alan_kasa_id = k.kasa_id) OR (o.odeyen_kasa_id = k.kasa_id)))))
  GROUP BY k.kasa_id, k.kod, k.ad, k.para_birimi_id
UNION ALL
 SELECT 'BANKA'::character varying(10) AS hesap_kaynagi,
    b.banka_hesap_id AS hesap_id,
    b.iban AS hesap_tanimi,
    b.para_birimi_id,
    COALESCE(sum(
        CASE
            WHEN (o.alan_banka_hesap_id = b.banka_hesap_id) THEN o.tutar
            ELSE (0)::numeric
        END), 0.00) AS toplam_giris,
    COALESCE(sum(
        CASE
            WHEN (o.odeyen_banka_hesap_id = b.banka_hesap_id) THEN o.tutar
            ELSE (0)::numeric
        END), 0.00) AS toplam_cikis,
    COALESCE(sum(
        CASE
            WHEN (o.alan_banka_hesap_id = b.banka_hesap_id) THEN o.tutar
            WHEN (o.odeyen_banka_hesap_id = b.banka_hesap_id) THEN (- o.tutar)
            ELSE (0)::numeric
        END), 0.00) AS bakiye
   FROM (public.banka_hesaplari b
     LEFT JOIN public.odemeler o ON ((((o.durum)::text = 'ONAYLANDI'::text) AND ((o.alan_banka_hesap_id = b.banka_hesap_id) OR (o.odeyen_banka_hesap_id = b.banka_hesap_id)))))
  GROUP BY b.banka_hesap_id, b.iban, b.para_birimi_id;


--
-- Name: vw_siparis_sevk_durumu; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_siparis_sevk_durumu AS
 WITH sevk AS (
         SELECT d.siparis_detay_id,
            sum(public.fn_birim_cevir(v_1.urun_id, (d.birim_id)::integer, d.miktar)) AS sevk_edilen
           FROM ((public.irsaliye_detaylari d
             JOIN public.irsaliyeler i ON ((i.irsaliye_id = d.irsaliye_id)))
             JOIN public.urun_varyantlari v_1 ON ((v_1.varyant_id = d.varyant_id)))
          WHERE (((i.irsaliye_tipi)::text = 'SEVK'::text) AND ((i.durum)::text <> 'IPTAL'::text) AND (d.siparis_detay_id IS NOT NULL))
          GROUP BY d.siparis_detay_id
        )
 SELECT s.siparis_id,
    s.siparis_no,
    s.alici_isletme_id,
    s.satici_isletme_id,
    sd.siparis_detay_id,
    sd.varyant_id,
    v.sku,
    u.temel_birim_id,
    public.fn_birim_cevir(v.urun_id, (sd.birim_id)::integer, sd.miktar) AS siparis_miktari,
    COALESCE(sv.sevk_edilen, (0)::numeric) AS sevk_edilen_miktar,
    GREATEST((public.fn_birim_cevir(v.urun_id, (sd.birim_id)::integer, sd.miktar) - COALESCE(sv.sevk_edilen, (0)::numeric)), (0)::numeric) AS kalan_miktar,
    GREATEST((COALESCE(sv.sevk_edilen, (0)::numeric) - public.fn_birim_cevir(v.urun_id, (sd.birim_id)::integer, sd.miktar)), (0)::numeric) AS fazla_sevk
   FROM ((((public.siparis_detaylari sd
     JOIN public.siparisler s ON ((s.siparis_id = sd.siparis_id)))
     JOIN public.urun_varyantlari v ON ((v.varyant_id = sd.varyant_id)))
     JOIN public.urunler u ON ((u.urun_id = v.urun_id)))
     LEFT JOIN sevk sv ON ((sv.siparis_detay_id = sd.siparis_detay_id)));


--
-- Name: vw_transfer_fire; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_transfer_fire AS
 SELECT s.isletme_id,
    t.transfer_id,
    t.transfer_no,
    t.durum,
    kd.kod AS kaynak_depo,
    hd.kod AS hedef_depo,
    d.transfer_detay_id,
    d.varyant_id,
    v.sku,
    l.lot_no,
    d.gonderilen_miktar,
    d.teslim_alinan_miktar,
    (d.gonderilen_miktar - d.teslim_alinan_miktar) AS fire_miktari,
    round((((d.gonderilen_miktar - d.teslim_alinan_miktar) / d.gonderilen_miktar) * (100)::numeric), 2) AS fire_yuzdesi
   FROM ((((((public.transfer_detaylari d
     JOIN public.depo_transferleri t ON ((t.transfer_id = d.transfer_id)))
     JOIN public.depolar kd ON ((kd.depo_id = t.kaynak_depo_id)))
     JOIN public.depolar hd ON ((hd.depo_id = t.hedef_depo_id)))
     JOIN public.isletme_subeleri s ON ((s.sube_id = kd.sube_id)))
     JOIN public.urun_varyantlari v ON ((v.varyant_id = d.varyant_id)))
     LEFT JOIN public.parti_lotlar l ON ((l.lot_id = d.lot_id)));


--
-- Name: adresler adres_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.adresler ALTER COLUMN adres_id SET DEFAULT nextval('public.adresler_adres_id_seq'::regclass);


--
-- Name: banka_hesaplari banka_hesap_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari ALTER COLUMN banka_hesap_id SET DEFAULT nextval('public.banka_hesaplari_banka_hesap_id_seq'::regclass);


--
-- Name: bankalar banka_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bankalar ALTER COLUMN banka_id SET DEFAULT nextval('public.bankalar_banka_id_seq'::regclass);


--
-- Name: birimler birim_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.birimler ALTER COLUMN birim_id SET DEFAULT nextval('public.birimler_birim_id_seq'::regclass);


--
-- Name: cari_hareketler cari_hareket_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler ALTER COLUMN cari_hareket_id SET DEFAULT nextval('public.cari_hareketler_cari_hareket_id_seq'::regclass);


--
-- Name: cari_risk_limitleri risk_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri ALTER COLUMN risk_id SET DEFAULT nextval('public.cari_risk_limitleri_risk_id_seq'::regclass);


--
-- Name: cek_senetler cek_senet_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler ALTER COLUMN cek_senet_id SET DEFAULT nextval('public.cek_senetler_cek_senet_id_seq'::regclass);


--
-- Name: depo_bolgeleri bolge_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_bolgeleri ALTER COLUMN bolge_id SET DEFAULT nextval('public.depo_bolgeleri_bolge_id_seq'::regclass);


--
-- Name: depo_lokasyonlari lokasyon_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_lokasyonlari ALTER COLUMN lokasyon_id SET DEFAULT nextval('public.depo_lokasyonlari_lokasyon_id_seq'::regclass);


--
-- Name: depo_transferleri transfer_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri ALTER COLUMN transfer_id SET DEFAULT nextval('public.depo_transferleri_transfer_id_seq'::regclass);


--
-- Name: depolar depo_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depolar ALTER COLUMN depo_id SET DEFAULT nextval('public.depolar_depo_id_seq'::regclass);


--
-- Name: doviz_kurlari kur_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.doviz_kurlari ALTER COLUMN kur_id SET DEFAULT nextval('public.doviz_kurlari_kur_id_seq'::regclass);


--
-- Name: fatura_detaylari fatura_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fatura_detaylari ALTER COLUMN fatura_detay_id SET DEFAULT nextval('public.fatura_detaylari_fatura_detay_id_seq'::regclass);


--
-- Name: faturalar fatura_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar ALTER COLUMN fatura_id SET DEFAULT nextval('public.faturalar_fatura_id_seq'::regclass);


--
-- Name: hareket_tipleri hareket_tipi_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hareket_tipleri ALTER COLUMN hareket_tipi_id SET DEFAULT nextval('public.hareket_tipleri_hareket_tipi_id_seq'::regclass);


--
-- Name: ilceler ilce_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ilceler ALTER COLUMN ilce_id SET DEFAULT nextval('public.ilceler_ilce_id_seq'::regclass);


--
-- Name: iller il_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.iller ALTER COLUMN il_id SET DEFAULT nextval('public.iller_il_id_seq'::regclass);


--
-- Name: irsaliye_detaylari irsaliye_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari ALTER COLUMN irsaliye_detay_id SET DEFAULT nextval('public.irsaliye_detaylari_irsaliye_detay_id_seq'::regclass);


--
-- Name: irsaliyeler irsaliye_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler ALTER COLUMN irsaliye_id SET DEFAULT nextval('public.irsaliyeler_irsaliye_id_seq'::regclass);


--
-- Name: isletme_subeleri sube_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletme_subeleri ALTER COLUMN sube_id SET DEFAULT nextval('public.isletme_subeleri_sube_id_seq'::regclass);


--
-- Name: isletmeler isletme_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletmeler ALTER COLUMN isletme_id SET DEFAULT nextval('public.isletmeler_isletme_id_seq'::regclass);


--
-- Name: kasalar kasa_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar ALTER COLUMN kasa_id SET DEFAULT nextval('public.kasalar_kasa_id_seq'::regclass);


--
-- Name: kategoriler kategori_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kategoriler ALTER COLUMN kategori_id SET DEFAULT nextval('public.kategoriler_kategori_id_seq'::regclass);


--
-- Name: kullanicilar kullanici_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanicilar ALTER COLUMN kullanici_id SET DEFAULT nextval('public.kullanicilar_kullanici_id_seq'::regclass);


--
-- Name: markalar marka_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.markalar ALTER COLUMN marka_id SET DEFAULT nextval('public.markalar_marka_id_seq'::regclass);


--
-- Name: musteri_ozel_fiyatlar ozel_fiyat_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar ALTER COLUMN ozel_fiyat_id SET DEFAULT nextval('public.musteri_ozel_fiyatlar_ozel_fiyat_id_seq'::regclass);


--
-- Name: odeme_yontemleri yontem_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_yontemleri ALTER COLUMN yontem_id SET DEFAULT nextval('public.odeme_yontemleri_yontem_id_seq'::regclass);


--
-- Name: odemeler odeme_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler ALTER COLUMN odeme_id SET DEFAULT nextval('public.odemeler_odeme_id_seq'::regclass);


--
-- Name: para_birimleri para_birimi_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.para_birimleri ALTER COLUMN para_birimi_id SET DEFAULT nextval('public.para_birimleri_para_birimi_id_seq'::regclass);


--
-- Name: parti_lotlar lot_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar ALTER COLUMN lot_id SET DEFAULT nextval('public.parti_lotlar_lot_id_seq'::regclass);


--
-- Name: roller rol_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roller ALTER COLUMN rol_id SET DEFAULT nextval('public.roller_rol_id_seq'::regclass);


--
-- Name: sevkiyatlar sevkiyat_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sevkiyatlar ALTER COLUMN sevkiyat_id SET DEFAULT nextval('public.sevkiyatlar_sevkiyat_id_seq'::regclass);


--
-- Name: siparis_detaylari siparis_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari ALTER COLUMN siparis_detay_id SET DEFAULT nextval('public.siparis_detaylari_siparis_detay_id_seq'::regclass);


--
-- Name: siparis_durum_tarihcesi tarihce_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi ALTER COLUMN tarihce_id SET DEFAULT nextval('public.siparis_durum_tarihcesi_tarihce_id_seq'::regclass);


--
-- Name: siparis_durumlari durum_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durumlari ALTER COLUMN durum_id SET DEFAULT nextval('public.siparis_durumlari_durum_id_seq'::regclass);


--
-- Name: siparisler siparis_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler ALTER COLUMN siparis_id SET DEFAULT nextval('public.siparisler_siparis_id_seq'::regclass);


--
-- Name: sistem_loglari log_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sistem_loglari ALTER COLUMN log_id SET DEFAULT nextval('public.sistem_loglari_log_id_seq'::regclass);


--
-- Name: stok_bakiyeleri stok_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri ALTER COLUMN stok_id SET DEFAULT nextval('public.stok_bakiyeleri_stok_id_seq'::regclass);


--
-- Name: stok_hareketleri hareket_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri ALTER COLUMN hareket_id SET DEFAULT nextval('public.stok_hareketleri_hareket_id_seq'::regclass);


--
-- Name: stok_rezervasyonlari rezervasyon_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_rezervasyonlari ALTER COLUMN rezervasyon_id SET DEFAULT nextval('public.stok_rezervasyonlari_rezervasyon_id_seq'::regclass);


--
-- Name: stok_sayim_detaylari sayim_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari ALTER COLUMN sayim_detay_id SET DEFAULT nextval('public.stok_sayim_detaylari_sayim_detay_id_seq'::regclass);


--
-- Name: stok_sayimlari sayim_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayimlari ALTER COLUMN sayim_id SET DEFAULT nextval('public.stok_sayimlari_sayim_id_seq'::regclass);


--
-- Name: teklif_detaylari teklif_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklif_detaylari ALTER COLUMN teklif_detay_id SET DEFAULT nextval('public.teklif_detaylari_teklif_detay_id_seq'::regclass);


--
-- Name: teklifler teklif_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler ALTER COLUMN teklif_id SET DEFAULT nextval('public.teklifler_teklif_id_seq'::regclass);


--
-- Name: transfer_detaylari transfer_detay_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari ALTER COLUMN transfer_detay_id SET DEFAULT nextval('public.transfer_detaylari_transfer_detay_id_seq'::regclass);


--
-- Name: ulkeler ulke_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ulkeler ALTER COLUMN ulke_id SET DEFAULT nextval('public.ulkeler_ulke_id_seq'::regclass);


--
-- Name: urun_birim_donusumleri donusum_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri ALTER COLUMN donusum_id SET DEFAULT nextval('public.urun_birim_donusumleri_donusum_id_seq'::regclass);


--
-- Name: urun_fiyat_gecmisi gecmis_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_fiyat_gecmisi ALTER COLUMN gecmis_id SET DEFAULT nextval('public.urun_fiyat_gecmisi_gecmis_id_seq'::regclass);


--
-- Name: urun_varyantlari varyant_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari ALTER COLUMN varyant_id SET DEFAULT nextval('public.urun_varyantlari_varyant_id_seq'::regclass);


--
-- Name: urunler urun_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler ALTER COLUMN urun_id SET DEFAULT nextval('public.urunler_urun_id_seq'::regclass);


--
-- Name: vergi_daireleri vergi_dairesi_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_daireleri ALTER COLUMN vergi_dairesi_id SET DEFAULT nextval('public.vergi_daireleri_vergi_dairesi_id_seq'::regclass);


--
-- Name: vergi_oran_donemleri donem_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_oran_donemleri ALTER COLUMN donem_id SET DEFAULT nextval('public.vergi_oran_donemleri_donem_id_seq'::regclass);


--
-- Name: vergi_tanimlari vergi_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_tanimlari ALTER COLUMN vergi_id SET DEFAULT nextval('public.vergi_tanimlari_vergi_id_seq'::regclass);


--
-- Data for Name: adresler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.adresler (adres_id, isletme_id, ilce_id, adres_tipi, baslik, acik_adres, posta_kodu) FROM stdin;
1	1	1	MERKEZ	Anadolu Tedarik Genel Merkez	Organize Sanayi Bölgesi 1. Cadde No: 14	34490
2	1	2	SUBE	Anadolu Tedarik Kuzey Lojistik Sahası	Lojistik Köyü Depolar Bulvarı No: 8	34956
3	2	3	MERKEZ	Marmara Sağlık Merkez Kampüs	Sağlık Caddesi Merkez Blok No: 1	34710
4	2	4	SEVK	Marmara Sağlık Ek Hizmet Binası Teslimat Kapısı	Yenişehir Bulvarı B Kapısı No: 42	34750
5	3	5	MERKEZ	Ege Lojistik Merkez Garaj	Nakliyeciler Sitesi 3. Blok No: 22	35040
\.


--
-- Data for Name: banka_hesaplari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.banka_hesaplari (banka_hesap_id, isletme_id, banka_id, para_birimi_id, iban, hesap_tipi) FROM stdin;
1	1	1	1	TR330006100519786457841326	VADESIZ
2	2	2	1	TR120006200000112345678901	DBS
\.


--
-- Data for Name: bankalar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bankalar (banka_id, eft_kodu, ad) FROM stdin;
1	0010	T.C. Ziraat Bankası A.Ş.
2	0015	Türkiye Vakıflar Bankası T.A.O.
3	0046	Akbank T.A.Ş.
4	0062	Türkiye Garanti Bankası A.Ş.
5	0064	Türkiye İş Bankası A.Ş.
\.


--
-- Data for Name: birimler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.birimler (birim_id, kod, ad, unece_kodu, kesirli_mi) FROM stdin;
1	ADET	Adet	C62	f
2	KOLI	Koli	BX	f
3	PALET	Palet	PF	f
4	KG	Kilogram	KGM	t
5	LT	Litre	LTR	t
\.


--
-- Data for Name: cari_hareketler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cari_hareketler (cari_hareket_id, alacakli_isletme_id, borclu_isletme_id, fatura_id, odeme_id, ters_kayit_mi, para_birimi_id, borc_tutari, alacak_tutari, kur_degeri, vade_tarihi, islem_tarihi) FROM stdin;
1	1	2	1	\N	f	1	4650.00	0.00	1.0000	2027-02-22	2026-12-27 19:07:44.953397+03
2	1	2	3	\N	f	1	600.00	0.00	1.0000	2027-03-12	2026-12-27 19:07:44.953397+03
3	1	2	4	\N	f	1	480.00	0.00	1.0000	2027-03-17	2026-12-27 19:07:44.953397+03
4	2	1	\N	1	f	1	0.00	7000.00	1.0000	\N	2026-12-27 19:07:44.96163+03
5	2	1	\N	2	f	1	0.00	15000.00	1.0000	\N	2026-12-27 19:07:44.96163+03
6	1	2	\N	\N	f	1	25000.00	0.00	1.0000	2027-01-31	2026-12-27 19:07:44.966828+03
7	2	1	\N	\N	f	1	0.00	10000.00	1.0000	2027-02-15	2026-12-27 19:07:44.966828+03
8	1	2	\N	4	f	1	0.00	5000.00	1.0000	\N	2026-12-27 19:07:44.967208+03
\.


--
-- Data for Name: cari_risk_limitleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cari_risk_limitleri (risk_id, alacakli_isletme_id, borclu_isletme_id, para_birimi_id, acik_hesap_limiti, cek_senet_limiti, siparis_engelle_mi) FROM stdin;
1	1	2	1	150000.00	250000.00	t
2	2	1	1	50000.00	0.00	t
\.


--
-- Data for Name: cek_senetler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cek_senetler (cek_senet_id, evrak_tipi, portfoy_no, seri_no, banka_id, kesideci_isletme_id, alacakli_isletme_id, para_birimi_id, tutar, duzenleme_tarihi, vade_tarihi, durum) FROM stdin;
1	CEK	PRT-2027-0001	CK-123456	1	1	2	1	15000.00	2027-01-05	2027-02-05	PORTFOYDE
2	SENET	PRT-2027-0002	SN-000789	\N	2	1	1	8000.00	2027-01-05	2027-03-05	PORTFOYDE
\.


--
-- Data for Name: depo_bolgeleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.depo_bolgeleri (bolge_id, depo_id, kod, bolge_tipi) FROM stdin;
1	1	MK-01	MAL_KABUL
2	1	RAF-A	RAF
3	2	SOG-01	SOGUK
4	2	SEVK-01	SEVK
\.


--
-- Data for Name: depo_lokasyonlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.depo_lokasyonlari (lokasyon_id, bolge_id, koridor, raf, kat, goz, barkod, aktif_mi) FROM stdin;
1	1	GENEL	00	00	00	LOC-MRK-GENEL	t
2	2	A	01	01	01	LOC-MRK-A010101	t
3	2	A	01	02	01	LOC-MRK-A010201	t
4	4	GENEL	00	00	00	LOC-SOG-GENEL	t
5	3	S	01	01	01	LOC-SOG-S010101	t
\.


--
-- Data for Name: depo_transferleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.depo_transferleri (transfer_id, transfer_no, kaynak_depo_id, hedef_depo_id, talep_eden_id, onaylayan_id, durum, talep_tarihi) FROM stdin;
1	TRF-2027-0001	1	2	1	\N	TALEP	2027-01-05 09:00:00+03
2	TRF-2027-0002	2	1	1	1	TAMAM	2027-01-08 11:15:00+03
\.


--
-- Data for Name: depolar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.depolar (depo_id, sube_id, kod, ad, depo_tipi, min_sicaklik_c, max_sicaklik_c) FROM stdin;
1	1	DEP-MRK-01	Anadolu Tedarik Merkez Ana Depo	ANA	15.00	25.00
2	2	DEP-SOG-01	Anadolu Tedarik Kuzey Soğuk Zincir Deposu	SOGUK	2.00	8.00
\.


--
-- Data for Name: doviz_kurlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.doviz_kurlari (kur_id, para_birimi_id, kur_tarihi, alis, satis) FROM stdin;
1	2	2026-12-01	34.8000	34.9200
2	2	2026-12-02	34.8500	34.9800
3	3	2026-12-01	36.7000	36.8500
4	3	2026-12-02	36.7800	36.9400
\.


--
-- Data for Name: fatura_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.fatura_detaylari (fatura_detay_id, fatura_id, irsaliye_detay_id, aciklama, miktar, birim_fiyat, iskonto_orani, kdv_orani, tevkifat_orani) FROM stdin;
1	1	1	\N	10.000	250.00	5.00	20.00	0.00
2	1	\N	Nakliye ve sigorta bedeli	1.000	1500.00	0.00	20.00	0.00
3	2	\N	Dönem sonu fiyat farkı yansıtması	1.000	800.00	0.00	20.00	0.00
4	3	\N	Depo düzenleme danışmanlık hizmeti	1.000	500.00	0.00	20.00	0.00
5	4	\N	Raf etiketleme hizmeti	1.000	400.00	0.00	20.00	0.00
\.


--
-- Data for Name: faturalar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.faturalar (fatura_id, fatura_no, ettn, fatura_tipi, senaryo, duzenleyen_isletme_id, alici_isletme_id, fatura_adres_id, para_birimi_id, kur_degeri, kesim_tarihi, vade_tarihi, genel_toplam, durum) FROM stdin;
2	FTR2026000002	\N	SATIS	TEMEL	1	2	3	1	1.0000	2027-01-25	2027-02-25	960.00	TASLAK
1	FTR2026000001	550e8400-e29b-41d4-a716-446655440001	SATIS	TICARI	1	2	3	1	1.0000	2027-01-22	2027-02-22	4650.00	ONAYLANDI
3	FTR2026000003	\N	SATIS	TEMEL	1	2	3	1	1.0000	2027-02-10	2027-03-12	600.00	ONAYLANDI
4	FTR2026000004	\N	SATIS	TEMEL	1	2	3	1	1.0000	2027-02-15	2027-03-17	480.00	ONAYLANDI
\.


--
-- Data for Name: hareket_tipleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.hareket_tipleri (hareket_tipi_id, kod, ad, yon) FROM stdin;
1	ALIS_GIRIS	Alış Mal Kabul Girişi	1
2	SATIS_CIKIS	Satış Sevkiyat Çıkışı	-1
3	IADE_GIRIS	Satış İade Girişi	1
4	IADE_CIKIS	Alış İade Çıkışı	-1
5	TRANSFER_CIKIS	Depolar Arası Transfer Çıkışı	-1
6	TRANSFER_GIRIS	Depolar Arası Transfer Girişi	1
7	SAYIM_FAZLA	Stok Sayım Fazlası Girişi	1
8	SAYIM_EKSIK	Stok Sayım Eksiği Çıkışı	-1
\.


--
-- Data for Name: ilceler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ilceler (ilce_id, il_id, ad) FROM stdin;
1	1	Kadıköy
2	1	Başakşehir
3	2	Çankaya
4	2	Yenimahalle
5	3	Konak
6	3	Bornova
7	4	Nilüfer
8	4	Osmangazi
9	5	İzmit
10	5	Gebze
\.


--
-- Data for Name: iller; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.iller (il_id, ulke_id, plaka_kodu, ad) FROM stdin;
1	1	34	İstanbul
2	1	06	Ankara
3	1	35	İzmir
4	1	16	Bursa
5	1	41	Kocaeli
\.


--
-- Data for Name: irsaliye_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.irsaliye_detaylari (irsaliye_detay_id, irsaliye_id, siparis_detay_id, varyant_id, lot_id, birim_id, miktar, kaynak_lokasyon_id, hedef_lokasyon_id, teslim_alinan_miktar) FROM stdin;
1	1	1	1	1	1	500.000	2	\N	500.000
2	1	2	1	1	1	50.000	2	\N	50.000
3	2	\N	1	1	1	20.000	\N	1	\N
\.


--
-- Data for Name: irsaliyeler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.irsaliyeler (irsaliye_id, irsaliye_no, ettn, irsaliye_tipi, gonderen_isletme_id, alici_isletme_id, teslimat_adres_id, sevkiyat_id, sevk_tarihi, durum) FROM stdin;
1	IRS-2027-000001	7f9c2b1e-5d3a-4e8f-9b21-6c4d2a1e0f11	SEVK	1	2	4	1	2027-01-20 08:00:00+03	ONAYLANDI
2	IRS-2027-000002	\N	IADE	2	1	1	\N	2027-02-03 10:00:00+03	TASLAK
\.


--
-- Data for Name: isletme_subeleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.isletme_subeleri (sube_id, isletme_id, adres_id, sube_kodu, ad, merkez_mi) FROM stdin;
1	1	1	MRK-01	Anadolu Tedarik Merkez Şube	t
2	1	2	SUB-02	Anadolu Tedarik Kuzey Depo Şubesi	f
3	2	3	MRK-01	Marmara Sağlık Merkez Kampüs Şubesi	t
\.


--
-- Data for Name: isletmeler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.isletmeler (isletme_id, vergi_no, vergi_dairesi_id, isletme_tipi, mersis_no, unvan, kisa_ad, e_fatura_mukellefi_mi, platform_kullanicisi_mi, aktif_mi) FROM stdin;
1	1234567890	1	HER_IKISI	0123456789000015	Anadolu Medikal ve Endüstriyel Tedarik Ticaret A.Ş.	Anadolu Tedarik	t	t	t
2	9876543210	2	ALICI	0987654321000019	Marmara Özel Sağlık ve Hastane Hizmetleri A.Ş.	Marmara Sağlık	t	t	t
3	4567890123	3	LOJISTIK	0456789012300012	Ege Hızlı Lojistik ve Soğuk Zincir Taşımacılık Ltd. Şti.	Ege Lojistik	t	f	t
\.


--
-- Data for Name: kasalar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.kasalar (kasa_id, sube_id, para_birimi_id, kod, ad, sorumlu_id) FROM stdin;
1	1	1	KASA-001	Merkez Nakit Kasası	1
\.


--
-- Data for Name: kategoriler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.kategoriler (kategori_id, ust_kategori_id, kod, ad, lot_zorunlu_mu, skt_zorunlu_mu) FROM stdin;
1	\N	MEDIKAL	Medikal Ürünler	f	f
2	\N	GIDA	Gıda Ürünleri	f	f
3	1	MED-SARF	Tek Kullanımlık Sarf Malzemeleri	t	t
4	1	MED-CIHAZ	Medikal Cihazlar	f	f
5	2	GIDA-ICECEK	İçecekler	t	t
\.


--
-- Data for Name: kullanici_rolleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.kullanici_rolleri (kullanici_id, rol_id, atayan_id, atanma_tarihi) FROM stdin;
1	1	\N	2026-12-27 19:07:44.868617+03
2	3	1	2026-12-27 19:07:44.868617+03
\.


--
-- Data for Name: kullanicilar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.kullanicilar (kullanici_id, isletme_id, kullanici_adi, email, sifre_hash, ad, soyad, aktif_mi, son_giris) FROM stdin;
1	1	zekeriya.admin	zekeriya@anadolutedarik.com	$2a$12$GR7098yctFrkgjVULZwmzuZCn13zfJ1IZZw2yqTqnscE9UijAnwQW	Zekeriya	Tunga	t	\N
2	2	marmara.satinalma	satinalma@marmarasaglik.com	$2a$12$V4uO1QLrxkjwntknizodp.LYr1swf3biR.Fok1kusB8JsQ2U0IKLe	Mehmet	Aydın	t	\N
\.


--
-- Data for Name: markalar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.markalar (marka_id, kod, ad, mensei_ulke_id) FROM stdin;
1	BEYBI	Beybi	1
2	HARTMANN	Hartmann	2
3	3M	3M	3
\.


--
-- Data for Name: musteri_ozel_fiyatlar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.musteri_ozel_fiyatlar (ozel_fiyat_id, satici_isletme_id, alici_isletme_id, varyant_id, birim_id, para_birimi_id, ozel_fiyat, baslangic, bitis) FROM stdin;
1	1	2	1	1	1	13.00	2027-01-01	2027-06-30
\.


--
-- Data for Name: odeme_kapatmalari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.odeme_kapatmalari (odeme_id, fatura_id, tutar) FROM stdin;
4	1	4650.00
4	3	350.00
\.


--
-- Data for Name: odeme_yontemleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.odeme_yontemleri (yontem_id, kod, ad, cek_senet_gerektirir_mi, valor_gun) FROM stdin;
1	HAVALE_EFT	Havale / EFT	f	0
2	NAKIT	Nakit	f	0
3	KREDI_KARTI	Kredi Kartı	f	1
4	DBS	Doğrudan Borçlandırma Sistemi	f	0
5	CEK	Çek	t	0
6	SENET	Senet	t	0
7	MAHSUP	Mahsup	f	0
\.


--
-- Data for Name: odemeler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.odemeler (odeme_id, odeme_no, odeyen_isletme_id, alan_isletme_id, yontem_id, para_birimi_id, kur_degeri, tutar, odeme_tarihi, dekont_no, cek_senet_id, odeyen_kasa_id, odeyen_banka_hesap_id, alan_kasa_id, alan_banka_hesap_id, durum) FROM stdin;
1	ODM-2027-0001	1	2	1	1	1.0000	7000.00	2027-01-08	DKT-998877	\N	\N	1	\N	2	ONAYLANDI
2	ODM-2027-0002	1	2	5	1	1.0000	15000.00	2027-01-09	\N	1	\N	\N	\N	\N	ONAYLANDI
3	ODM-2027-0003	2	1	2	1	1.0000	500.00	2027-01-10	\N	\N	\N	\N	1	\N	IPTAL
4	ODM-2027-0004	2	1	1	1	1.0000	5000.00	2027-01-20	\N	\N	\N	\N	\N	\N	ONAYLANDI
\.


--
-- Data for Name: para_birimleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.para_birimleri (para_birimi_id, kod_iso, ad, sembol) FROM stdin;
1	TRY	Türk Lirası	₺
2	USD	ABD Doları	$
3	EUR	Euro	€
\.


--
-- Data for Name: parti_lotlar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.parti_lotlar (lot_id, varyant_id, tedarikci_isletme_id, lot_no, uretim_tarihi, son_kullanma_tarihi, kalite_durumu) FROM stdin;
1	1	1	LOT-2026-001	2026-01-10	2028-01-10	ONAYLI
2	2	1	LOT-2026-002	2026-06-01	2028-06-01	KARANTINA
3	3	\N	LOT-2026-003	2026-02-15	2027-02-15	RED
\.


--
-- Data for Name: roller; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.roller (rol_id, kod, ad) FROM stdin;
1	SUPER_ADMIN	Süper Admin
2	FIRMA_YONETICI	Firma Yöneticisi
3	SATINALMA	Satın Alma Uzmanı
4	SATIS	Satış Uzmanı
5	DEPO	Depo Sorumlusu
6	KALITE	Kalite Sorumlusu
7	LOJISTIK	Lojistik ve Sevkiyat Sorumlusu
8	MUHASEBE	Muhasebe Uzmanı
\.


--
-- Data for Name: sevkiyatlar; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sevkiyatlar (sevkiyat_id, tasiyici_isletme_id, plaka, sofor_ad_soyad, takip_no, cikis_tarihi, teslim_tarihi, teslim_alan, navlun_tutari, durum) FROM stdin;
1	3	35 EGE 101	Hasan Çelik	EGE-2027-000101	2027-01-20 08:00:00+03	2027-01-20 14:30:00+03	Ayşe Demir	1850.00	TESLIM
2	3	35 EGE 202	\N	\N	\N	\N	\N	0.00	PLANLANDI
\.


--
-- Data for Name: siparis_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.siparis_detaylari (siparis_detay_id, siparis_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani, mal_fazlasi_mi) FROM stdin;
1	1	1	1	500.000	12.00	5.00	20.00	f
2	1	1	1	50.000	0.00	0.00	20.00	t
3	2	1	1	1000.000	11.50	0.00	20.00	f
\.


--
-- Data for Name: siparis_durum_tarihcesi; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.siparis_durum_tarihcesi (tarihce_id, siparis_id, eski_durum_id, yeni_durum_id, kullanici_id, degisim_tarihi) FROM stdin;
1	1	\N	1	2	2026-12-27 19:07:44.924546+03
2	1	1	2	2	2026-12-27 19:07:44.924546+03
3	1	2	3	1	2026-12-27 19:07:44.924546+03
\.


--
-- Data for Name: siparis_durumlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.siparis_durumlari (durum_id, kod, ad, sira_no, stok_rezerve_eder_mi, iptal_edilebilir_mi) FROM stdin;
1	TASLAK	Taslak	1	f	t
2	ONAY_BEKLIYOR	Onay Bekliyor	2	f	t
3	ONAYLANDI	Onaylandı	3	t	t
4	HAZIRLANIYOR	Hazırlanıyor	4	t	t
5	KISMI_SEVK	Kısmi Sevk	5	t	f
6	TAMAMLANDI	Tamamlandı	6	f	f
7	IPTAL	İptal Edildi	7	f	f
\.


--
-- Data for Name: siparisler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.siparisler (siparis_id, siparis_no, alici_isletme_id, satici_isletme_id, teklif_id, teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id, kur_degeri, siparis_tarihi, genel_toplam, olusturan_id) FROM stdin;
1	SIP-2027-0001	2	1	2	3	3	3	1	1.0000	2026-12-27 19:07:44.917298+03	6840.00	2
2	SIP-2027-0002	2	1	\N	3	3	1	1	1.0000	2026-12-27 19:07:44.917298+03	13800.00	2
\.


--
-- Data for Name: sistem_loglari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sistem_loglari (log_id, kullanici_id, tablo_adi, kayit_id, islem, eski_veri, yeni_veri, islem_tarihi) FROM stdin;
1	\N	siparisler	1	UPDATE	{"durum_id": 3, "teklif_id": 2, "kur_degeri": 1.0000, "siparis_id": 1, "siparis_no": "SIP-2027-0001", "genel_toplam": 6840.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	{"durum_id": 3, "teklif_id": 2, "kur_degeri": 1.0000, "siparis_id": 1, "siparis_no": "SIP-2027-0001", "genel_toplam": 6840.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	2026-12-27 19:07:44.920881+03
2	\N	siparisler	1	UPDATE	{"durum_id": 3, "teklif_id": 2, "kur_degeri": 1.0000, "siparis_id": 1, "siparis_no": "SIP-2027-0001", "genel_toplam": 6840.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	{"durum_id": 3, "teklif_id": 2, "kur_degeri": 1.0000, "siparis_id": 1, "siparis_no": "SIP-2027-0001", "genel_toplam": 6840.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	2026-12-27 19:07:44.920881+03
3	\N	siparisler	2	UPDATE	{"durum_id": 1, "teklif_id": null, "kur_degeri": 1.0000, "siparis_id": 2, "siparis_no": "SIP-2027-0002", "genel_toplam": 13800.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	{"durum_id": 1, "teklif_id": null, "kur_degeri": 1.0000, "siparis_id": 2, "siparis_no": "SIP-2027-0002", "genel_toplam": 13800.00, "olusturan_id": 2, "para_birimi_id": 1, "siparis_tarihi": "2026-12-27T19:07:44.917298+03:00", "fatura_adres_id": 3, "alici_isletme_id": 2, "satici_isletme_id": 1, "teslimat_adres_id": 3}	2026-12-27 19:07:44.920881+03
4	1	faturalar	1	UPDATE	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "TASLAK", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 0.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "TASLAK", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 4650.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.949588+03
5	1	faturalar	1	UPDATE	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "TASLAK", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 4650.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "TASLAK", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 4650.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.949588+03
6	1	faturalar	2	UPDATE	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 2, "fatura_no": "FTR2026000002", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-25", "genel_toplam": 0.00, "kesim_tarihi": "2027-01-25", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 2, "fatura_no": "FTR2026000002", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-25", "genel_toplam": 960.00, "kesim_tarihi": "2027-01-25", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.949588+03
7	1	faturalar	3	UPDATE	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 3, "fatura_no": "FTR2026000003", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-12", "genel_toplam": 0.00, "kesim_tarihi": "2027-02-10", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 3, "fatura_no": "FTR2026000003", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-12", "genel_toplam": 600.00, "kesim_tarihi": "2027-02-10", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.949588+03
8	1	faturalar	4	UPDATE	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 4, "fatura_no": "FTR2026000004", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-17", "genel_toplam": 0.00, "kesim_tarihi": "2027-02-15", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 4, "fatura_no": "FTR2026000004", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-17", "genel_toplam": 480.00, "kesim_tarihi": "2027-02-15", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.949588+03
9	1	faturalar	1	UPDATE	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "TASLAK", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 4650.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": "550e8400-e29b-41d4-a716-446655440001", "durum": "ONAYLANDI", "senaryo": "TICARI", "fatura_id": 1, "fatura_no": "FTR2026000001", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-02-22", "genel_toplam": 4650.00, "kesim_tarihi": "2027-01-22", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.953397+03
10	1	faturalar	3	UPDATE	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 3, "fatura_no": "FTR2026000003", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-12", "genel_toplam": 600.00, "kesim_tarihi": "2027-02-10", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": null, "durum": "ONAYLANDI", "senaryo": "TEMEL", "fatura_id": 3, "fatura_no": "FTR2026000003", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-12", "genel_toplam": 600.00, "kesim_tarihi": "2027-02-10", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.953397+03
11	1	faturalar	4	UPDATE	{"ettn": null, "durum": "TASLAK", "senaryo": "TEMEL", "fatura_id": 4, "fatura_no": "FTR2026000004", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-17", "genel_toplam": 480.00, "kesim_tarihi": "2027-02-15", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	{"ettn": null, "durum": "ONAYLANDI", "senaryo": "TEMEL", "fatura_id": 4, "fatura_no": "FTR2026000004", "kur_degeri": 1.0000, "fatura_tipi": "SATIS", "vade_tarihi": "2027-03-17", "genel_toplam": 480.00, "kesim_tarihi": "2027-02-15", "para_birimi_id": 1, "fatura_adres_id": 3, "alici_isletme_id": 2, "duzenleyen_isletme_id": 1}	2026-12-27 19:07:44.953397+03
12	1	Isletmeler	1	INSERT	\N	{"unvan": "Anadolu Medikal ve Endüstriyel Tedarik Ticaret A.Ş.", "aktif_mi": true, "vergi_no": "1234567890"}	2026-12-27 19:07:44.981074+03
13	1	Depolar	1	UPDATE	{"kod": "DEP-MRK-01", "max_sicaklik_c": 25.00, "min_sicaklik_c": 15.00}	{"kod": "DEP-MRK-01", "max_sicaklik_c": 24.00, "min_sicaklik_c": 16.00}	2026-12-27 19:07:44.981074+03
14	\N	Musteri_Ozel_Fiyatlar	1	DELETE	{"ozel_fiyat": 13.50, "alici_isletme_id": 2}	\N	2026-12-27 19:07:44.981074+03
\.


--
-- Data for Name: stok_bakiyeleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stok_bakiyeleri (stok_id, varyant_id, lokasyon_id, lot_id, fiziksel_miktar, rezerve_miktar) FROM stdin;
2	4	3	\N	40.000	0.000
1	1	2	1	1150.000	0.000
3	2	5	2	595.000	0.000
4	2	3	2	195.000	0.000
\.


--
-- Data for Name: stok_hareketleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stok_hareketleri (hareket_id, hareket_tipi_id, varyant_id, lokasyon_id, lot_id, miktar, birim_maliyet, irsaliye_detay_id, transfer_detay_id, sayim_detay_id, kullanici_id, islem_tarihi) FROM stdin;
1	7	1	2	1	1700.000	9.8000	\N	\N	1	1	2027-01-02 09:30:00+03
2	7	4	3	\N	40.000	120.0000	\N	\N	2	1	2027-01-02 09:35:00+03
3	7	2	5	2	800.000	9.8000	\N	\N	3	1	2027-01-02 10:30:00+03
4	2	1	2	1	500.000	\N	1	\N	\N	1	2026-12-27 19:07:44.933141+03
5	2	1	2	1	50.000	\N	2	\N	\N	1	2026-12-27 19:07:44.933141+03
6	8	2	5	2	5.000	\N	\N	\N	4	1	2026-12-27 19:07:44.943872+03
7	5	2	5	2	200.000	\N	\N	2	\N	1	2026-12-27 19:07:44.943872+03
8	6	2	3	2	195.000	\N	\N	2	\N	1	2026-12-27 19:07:44.943872+03
\.


--
-- Data for Name: stok_rezervasyonlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stok_rezervasyonlari (rezervasyon_id, siparis_detay_id, lokasyon_id, lot_id, miktar, durum, olusturma_tarihi) FROM stdin;
1	1	2	1	500.000	SEVK	2026-12-27 19:07:44.925818+03
\.


--
-- Data for Name: stok_sayim_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stok_sayim_detaylari (sayim_detay_id, sayim_id, lokasyon_id, varyant_id, lot_id, sistem_miktari, sayilan_miktar) FROM stdin;
1	1	2	1	1	0.000	1700.000
2	1	3	4	\N	0.000	40.000
3	2	5	2	2	0.000	800.000
4	3	5	2	2	800.000	795.000
\.


--
-- Data for Name: stok_sayimlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stok_sayimlari (sayim_id, sayim_no, depo_id, sayim_tipi, sorumlu_id, baslangic, durum) FROM stdin;
1	SAY-2027-0001	1	ACILIS	1	2027-01-02 08:00:00+03	ONAYLANDI
2	SAY-2027-0003	2	ACILIS	1	2027-01-02 10:00:00+03	ONAYLANDI
3	SAY-2027-0002	2	SPOT	1	2027-01-10 14:00:00+03	ONAYLANDI
\.


--
-- Data for Name: teklif_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.teklif_detaylari (teklif_detay_id, teklif_id, varyant_id, birim_id, miktar, birim_fiyat, iskonto_orani, kdv_orani, teslim_suresi_gun) FROM stdin;
1	2	1	1	500.000	12.00	5.00	20.00	7
2	2	1	1	100.000	8.00	0.00	20.00	\N
3	1	1	1	500.000	12.50	0.00	20.00	10
\.


--
-- Data for Name: teklifler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.teklifler (teklif_id, alici_isletme_id, satici_isletme_id, para_birimi_id, teklif_no, revizyon_no, kur_degeri, gecerlilik_bitis, odeme_vadesi_gun, genel_toplam, durum) FROM stdin;
3	2	1	1	TKL-2027-0002	1	1.0000	2027-03-01	0	0.00	TASLAK
1	2	1	1	TKL-2027-0001	1	1.0000	2027-02-10	30	7500.00	GONDERILDI
2	2	1	1	TKL-2027-0001	2	1.0000	2027-02-10	45	7800.00	SIPARIS
\.


--
-- Data for Name: transfer_detaylari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.transfer_detaylari (transfer_detay_id, transfer_id, varyant_id, lot_id, kaynak_lokasyon_id, hedef_lokasyon_id, gonderilen_miktar, teslim_alinan_miktar) FROM stdin;
1	1	1	1	2	4	100.000	\N
2	2	2	2	5	3	200.000	195.000
\.


--
-- Data for Name: ulkeler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ulkeler (ulke_id, iso_kodu, ad, varsayilan_pb_id) FROM stdin;
1	TR	Türkiye	1
2	DE	Almanya	3
3	US	Amerika Birleşik Devletleri	2
\.


--
-- Data for Name: urun_birim_donusumleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.urun_birim_donusumleri (donusum_id, urun_id, birim_id, carpan, barkod, agirlik_kg, hacim_desi) FROM stdin;
1	1	2	1000.0000	8691234500011	6.500	60.000
2	2	2	2000.0000	8691234500028	4.200	48.000
\.


--
-- Data for Name: urun_fiyat_gecmisi; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.urun_fiyat_gecmisi (gecmis_id, varyant_id, eski_fiyat, yeni_fiyat, degistiren_id, degisim_tarihi) FROM stdin;
1	1	12.90	14.50	1	2026-11-01 09:30:00+03
2	3	2.95	3.25	\N	2026-12-01 10:00:00+03
\.


--
-- Data for Name: urun_varyantlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.urun_varyantlari (varyant_id, urun_id, para_birimi_id, sku, gtin, varyant_adi, liste_fiyati, aktif_mi) FROM stdin;
1	1	1	ELD-NTR-001-S	08691234500110	S Beden	14.50	t
2	1	1	ELD-NTR-001-M	08691234500127	M Beden	14.50	t
3	2	1	MSK-CER-3K-MAVI	\N	Mavi	3.25	t
4	3	1	TRM-DIJ-01-STD	08691234500134	Standart	185.00	t
\.


--
-- Data for Name: urunler; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.urunler (urun_id, tanimlayan_isletme_id, kategori_id, marka_id, temel_birim_id, kdv_vergi_id, urun_kodu, ad, gtip_kodu, urun_tipi, aktif_mi) FROM stdin;
1	1	3	1	1	2	ELD-NTR-001	Nitril Muayene Eldiveni (Pudrasız)	401512	TICARI	t
2	1	3	3	1	2	MSK-CER-3K	Cerrahi Maske 3 Katlı Lastikli	630790	TICARI	t
3	1	4	\N	1	3	TRM-DIJ-01	Dijital Ateş Ölçer	902519	TICARI	t
\.


--
-- Data for Name: vergi_daireleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vergi_daireleri (vergi_dairesi_id, il_id, daire_kodu, ad) FROM stdin;
1	1	034251	İkitelli Vergi Dairesi
2	1	034260	Kadıköy Vergi Dairesi
3	2	006253	Çankaya Vergi Dairesi
4	3	035259	Kordon Vergi Dairesi
5	4	016251	Nilüfer Vergi Dairesi
\.


--
-- Data for Name: vergi_oran_donemleri; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vergi_oran_donemleri (donem_id, vergi_id, oran_yuzde, baslangic, bitis) FROM stdin;
1	3	18.00	2018-01-01	2023-07-09
2	3	20.00	2023-07-10	\N
3	2	8.00	2018-01-01	2023-07-09
4	2	10.00	2023-07-10	\N
5	1	1.00	2018-01-01	\N
6	4	70.00	2018-01-01	\N
\.


--
-- Data for Name: vergi_tanimlari; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vergi_tanimlari (vergi_id, vergi_tipi, kod, ad) FROM stdin;
1	KDV	KDV1	KDV %1
2	KDV	KDV10	KDV %10
3	KDV	KDV20	KDV %20
4	TEVKIFAT	TEV_7_10	KDV Tevkifatı 7/10
\.


--
-- Name: adresler_adres_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.adresler_adres_id_seq', 5, true);


--
-- Name: banka_hesaplari_banka_hesap_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.banka_hesaplari_banka_hesap_id_seq', 2, true);


--
-- Name: bankalar_banka_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bankalar_banka_id_seq', 5, true);


--
-- Name: birimler_birim_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.birimler_birim_id_seq', 5, true);


--
-- Name: cari_hareketler_cari_hareket_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cari_hareketler_cari_hareket_id_seq', 8, true);


--
-- Name: cari_risk_limitleri_risk_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cari_risk_limitleri_risk_id_seq', 2, true);


--
-- Name: cek_senetler_cek_senet_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cek_senetler_cek_senet_id_seq', 2, true);


--
-- Name: depo_bolgeleri_bolge_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.depo_bolgeleri_bolge_id_seq', 4, true);


--
-- Name: depo_lokasyonlari_lokasyon_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.depo_lokasyonlari_lokasyon_id_seq', 5, true);


--
-- Name: depo_transferleri_transfer_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.depo_transferleri_transfer_id_seq', 2, true);


--
-- Name: depolar_depo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.depolar_depo_id_seq', 2, true);


--
-- Name: doviz_kurlari_kur_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.doviz_kurlari_kur_id_seq', 4, true);


--
-- Name: fatura_detaylari_fatura_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.fatura_detaylari_fatura_detay_id_seq', 5, true);


--
-- Name: faturalar_fatura_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.faturalar_fatura_id_seq', 4, true);


--
-- Name: hareket_tipleri_hareket_tipi_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.hareket_tipleri_hareket_tipi_id_seq', 8, true);


--
-- Name: ilceler_ilce_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ilceler_ilce_id_seq', 10, true);


--
-- Name: iller_il_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.iller_il_id_seq', 5, true);


--
-- Name: irsaliye_detaylari_irsaliye_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.irsaliye_detaylari_irsaliye_detay_id_seq', 3, true);


--
-- Name: irsaliyeler_irsaliye_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.irsaliyeler_irsaliye_id_seq', 2, true);


--
-- Name: isletme_subeleri_sube_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.isletme_subeleri_sube_id_seq', 3, true);


--
-- Name: isletmeler_isletme_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.isletmeler_isletme_id_seq', 3, true);


--
-- Name: kasalar_kasa_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.kasalar_kasa_id_seq', 1, true);


--
-- Name: kategoriler_kategori_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.kategoriler_kategori_id_seq', 5, true);


--
-- Name: kullanicilar_kullanici_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.kullanicilar_kullanici_id_seq', 2, true);


--
-- Name: markalar_marka_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.markalar_marka_id_seq', 3, true);


--
-- Name: musteri_ozel_fiyatlar_ozel_fiyat_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.musteri_ozel_fiyatlar_ozel_fiyat_id_seq', 1, true);


--
-- Name: odeme_yontemleri_yontem_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.odeme_yontemleri_yontem_id_seq', 7, true);


--
-- Name: odemeler_odeme_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.odemeler_odeme_id_seq', 4, true);


--
-- Name: para_birimleri_para_birimi_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.para_birimleri_para_birimi_id_seq', 3, true);


--
-- Name: parti_lotlar_lot_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.parti_lotlar_lot_id_seq', 3, true);


--
-- Name: roller_rol_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.roller_rol_id_seq', 8, true);


--
-- Name: sevkiyatlar_sevkiyat_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.sevkiyatlar_sevkiyat_id_seq', 2, true);


--
-- Name: siparis_detaylari_siparis_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.siparis_detaylari_siparis_detay_id_seq', 3, true);


--
-- Name: siparis_durum_tarihcesi_tarihce_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.siparis_durum_tarihcesi_tarihce_id_seq', 3, true);


--
-- Name: siparis_durumlari_durum_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.siparis_durumlari_durum_id_seq', 7, true);


--
-- Name: siparisler_siparis_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.siparisler_siparis_id_seq', 2, true);


--
-- Name: sistem_loglari_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.sistem_loglari_log_id_seq', 14, true);


--
-- Name: stok_bakiyeleri_stok_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stok_bakiyeleri_stok_id_seq', 4, true);


--
-- Name: stok_hareketleri_hareket_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stok_hareketleri_hareket_id_seq', 8, true);


--
-- Name: stok_rezervasyonlari_rezervasyon_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stok_rezervasyonlari_rezervasyon_id_seq', 1, true);


--
-- Name: stok_sayim_detaylari_sayim_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stok_sayim_detaylari_sayim_detay_id_seq', 4, true);


--
-- Name: stok_sayimlari_sayim_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stok_sayimlari_sayim_id_seq', 3, true);


--
-- Name: teklif_detaylari_teklif_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.teklif_detaylari_teklif_detay_id_seq', 3, true);


--
-- Name: teklifler_teklif_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.teklifler_teklif_id_seq', 3, true);


--
-- Name: transfer_detaylari_transfer_detay_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.transfer_detaylari_transfer_detay_id_seq', 2, true);


--
-- Name: ulkeler_ulke_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ulkeler_ulke_id_seq', 3, true);


--
-- Name: urun_birim_donusumleri_donusum_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.urun_birim_donusumleri_donusum_id_seq', 2, true);


--
-- Name: urun_fiyat_gecmisi_gecmis_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.urun_fiyat_gecmisi_gecmis_id_seq', 2, true);


--
-- Name: urun_varyantlari_varyant_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.urun_varyantlari_varyant_id_seq', 4, true);


--
-- Name: urunler_urun_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.urunler_urun_id_seq', 3, true);


--
-- Name: vergi_daireleri_vergi_dairesi_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.vergi_daireleri_vergi_dairesi_id_seq', 5, true);


--
-- Name: vergi_oran_donemleri_donem_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.vergi_oran_donemleri_donem_id_seq', 6, true);


--
-- Name: vergi_tanimlari_vergi_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.vergi_tanimlari_vergi_id_seq', 4, true);


--
-- Name: adresler adresler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.adresler
    ADD CONSTRAINT adresler_pkey PRIMARY KEY (adres_id);


--
-- Name: banka_hesaplari banka_hesaplari_iban_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT banka_hesaplari_iban_key UNIQUE (iban);


--
-- Name: banka_hesaplari banka_hesaplari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT banka_hesaplari_pkey PRIMARY KEY (banka_hesap_id);


--
-- Name: bankalar bankalar_eft_kodu_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bankalar
    ADD CONSTRAINT bankalar_eft_kodu_key UNIQUE (eft_kodu);


--
-- Name: bankalar bankalar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bankalar
    ADD CONSTRAINT bankalar_pkey PRIMARY KEY (banka_id);


--
-- Name: birimler birimler_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.birimler
    ADD CONSTRAINT birimler_kod_key UNIQUE (kod);


--
-- Name: birimler birimler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.birimler
    ADD CONSTRAINT birimler_pkey PRIMARY KEY (birim_id);


--
-- Name: cari_hareketler cari_hareketler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT cari_hareketler_pkey PRIMARY KEY (cari_hareket_id);


--
-- Name: cari_risk_limitleri cari_risk_limitleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri
    ADD CONSTRAINT cari_risk_limitleri_pkey PRIMARY KEY (risk_id);


--
-- Name: cek_senetler cek_senetler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_pkey PRIMARY KEY (cek_senet_id);


--
-- Name: cek_senetler cek_senetler_portfoy_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_portfoy_no_key UNIQUE (portfoy_no);


--
-- Name: depo_bolgeleri depo_bolgeleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_bolgeleri
    ADD CONSTRAINT depo_bolgeleri_pkey PRIMARY KEY (bolge_id);


--
-- Name: depo_lokasyonlari depo_lokasyonlari_barkod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_lokasyonlari
    ADD CONSTRAINT depo_lokasyonlari_barkod_key UNIQUE (barkod);


--
-- Name: depo_lokasyonlari depo_lokasyonlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_lokasyonlari
    ADD CONSTRAINT depo_lokasyonlari_pkey PRIMARY KEY (lokasyon_id);


--
-- Name: depo_transferleri depo_transferleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_pkey PRIMARY KEY (transfer_id);


--
-- Name: depo_transferleri depo_transferleri_transfer_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_transfer_no_key UNIQUE (transfer_no);


--
-- Name: depolar depolar_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depolar
    ADD CONSTRAINT depolar_kod_key UNIQUE (kod);


--
-- Name: depolar depolar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depolar
    ADD CONSTRAINT depolar_pkey PRIMARY KEY (depo_id);


--
-- Name: doviz_kurlari doviz_kurlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.doviz_kurlari
    ADD CONSTRAINT doviz_kurlari_pkey PRIMARY KEY (kur_id);


--
-- Name: musteri_ozel_fiyatlar ex_musteri_ozel_fiyatlar_cakisma; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT ex_musteri_ozel_fiyatlar_cakisma EXCLUDE USING gist (satici_isletme_id WITH =, alici_isletme_id WITH =, varyant_id WITH =, birim_id WITH =, daterange(baslangic, bitis, '[]'::text) WITH &&);


--
-- Name: vergi_oran_donemleri ex_vergi_oran_donemleri_cakisma; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_oran_donemleri
    ADD CONSTRAINT ex_vergi_oran_donemleri_cakisma EXCLUDE USING gist (vergi_id WITH =, daterange(baslangic, bitis, '[]'::text) WITH &&);


--
-- Name: fatura_detaylari fatura_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fatura_detaylari
    ADD CONSTRAINT fatura_detaylari_pkey PRIMARY KEY (fatura_detay_id);


--
-- Name: faturalar faturalar_ettn_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_ettn_key UNIQUE (ettn);


--
-- Name: faturalar faturalar_fatura_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_fatura_no_key UNIQUE (fatura_no);


--
-- Name: faturalar faturalar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_pkey PRIMARY KEY (fatura_id);


--
-- Name: hareket_tipleri hareket_tipleri_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hareket_tipleri
    ADD CONSTRAINT hareket_tipleri_kod_key UNIQUE (kod);


--
-- Name: hareket_tipleri hareket_tipleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hareket_tipleri
    ADD CONSTRAINT hareket_tipleri_pkey PRIMARY KEY (hareket_tipi_id);


--
-- Name: ilceler ilceler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ilceler
    ADD CONSTRAINT ilceler_pkey PRIMARY KEY (ilce_id);


--
-- Name: iller iller_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.iller
    ADD CONSTRAINT iller_pkey PRIMARY KEY (il_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_pkey PRIMARY KEY (irsaliye_detay_id);


--
-- Name: irsaliyeler irsaliyeler_ettn_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_ettn_key UNIQUE (ettn);


--
-- Name: irsaliyeler irsaliyeler_irsaliye_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_irsaliye_no_key UNIQUE (irsaliye_no);


--
-- Name: irsaliyeler irsaliyeler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_pkey PRIMARY KEY (irsaliye_id);


--
-- Name: isletme_subeleri isletme_subeleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletme_subeleri
    ADD CONSTRAINT isletme_subeleri_pkey PRIMARY KEY (sube_id);


--
-- Name: isletmeler isletmeler_mersis_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletmeler
    ADD CONSTRAINT isletmeler_mersis_no_key UNIQUE (mersis_no);


--
-- Name: isletmeler isletmeler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletmeler
    ADD CONSTRAINT isletmeler_pkey PRIMARY KEY (isletme_id);


--
-- Name: isletmeler isletmeler_vergi_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletmeler
    ADD CONSTRAINT isletmeler_vergi_no_key UNIQUE (vergi_no);


--
-- Name: kasalar kasalar_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar
    ADD CONSTRAINT kasalar_kod_key UNIQUE (kod);


--
-- Name: kasalar kasalar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar
    ADD CONSTRAINT kasalar_pkey PRIMARY KEY (kasa_id);


--
-- Name: kategoriler kategoriler_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kategoriler
    ADD CONSTRAINT kategoriler_kod_key UNIQUE (kod);


--
-- Name: kategoriler kategoriler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kategoriler
    ADD CONSTRAINT kategoriler_pkey PRIMARY KEY (kategori_id);


--
-- Name: kullanici_rolleri kullanici_rolleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanici_rolleri
    ADD CONSTRAINT kullanici_rolleri_pkey PRIMARY KEY (kullanici_id, rol_id);


--
-- Name: kullanicilar kullanicilar_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanicilar
    ADD CONSTRAINT kullanicilar_email_key UNIQUE (email);


--
-- Name: kullanicilar kullanicilar_kullanici_adi_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanicilar
    ADD CONSTRAINT kullanicilar_kullanici_adi_key UNIQUE (kullanici_adi);


--
-- Name: kullanicilar kullanicilar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanicilar
    ADD CONSTRAINT kullanicilar_pkey PRIMARY KEY (kullanici_id);


--
-- Name: markalar markalar_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.markalar
    ADD CONSTRAINT markalar_kod_key UNIQUE (kod);


--
-- Name: markalar markalar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.markalar
    ADD CONSTRAINT markalar_pkey PRIMARY KEY (marka_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_pkey PRIMARY KEY (ozel_fiyat_id);


--
-- Name: odeme_yontemleri odeme_yontemleri_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_yontemleri
    ADD CONSTRAINT odeme_yontemleri_kod_key UNIQUE (kod);


--
-- Name: odeme_yontemleri odeme_yontemleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_yontemleri
    ADD CONSTRAINT odeme_yontemleri_pkey PRIMARY KEY (yontem_id);


--
-- Name: odemeler odemeler_cek_senet_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_cek_senet_id_key UNIQUE (cek_senet_id);


--
-- Name: odemeler odemeler_odeme_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_odeme_no_key UNIQUE (odeme_no);


--
-- Name: odemeler odemeler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_pkey PRIMARY KEY (odeme_id);


--
-- Name: para_birimleri para_birimleri_kod_iso_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.para_birimleri
    ADD CONSTRAINT para_birimleri_kod_iso_key UNIQUE (kod_iso);


--
-- Name: para_birimleri para_birimleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.para_birimleri
    ADD CONSTRAINT para_birimleri_pkey PRIMARY KEY (para_birimi_id);


--
-- Name: parti_lotlar parti_lotlar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar
    ADD CONSTRAINT parti_lotlar_pkey PRIMARY KEY (lot_id);


--
-- Name: odeme_kapatmalari pk_odeme_kapatmalari; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_kapatmalari
    ADD CONSTRAINT pk_odeme_kapatmalari PRIMARY KEY (odeme_id, fatura_id);


--
-- Name: roller roller_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roller
    ADD CONSTRAINT roller_kod_key UNIQUE (kod);


--
-- Name: roller roller_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roller
    ADD CONSTRAINT roller_pkey PRIMARY KEY (rol_id);


--
-- Name: sevkiyatlar sevkiyatlar_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sevkiyatlar
    ADD CONSTRAINT sevkiyatlar_pkey PRIMARY KEY (sevkiyat_id);


--
-- Name: siparis_detaylari siparis_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari
    ADD CONSTRAINT siparis_detaylari_pkey PRIMARY KEY (siparis_detay_id);


--
-- Name: siparis_durum_tarihcesi siparis_durum_tarihcesi_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi
    ADD CONSTRAINT siparis_durum_tarihcesi_pkey PRIMARY KEY (tarihce_id);


--
-- Name: siparis_durumlari siparis_durumlari_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durumlari
    ADD CONSTRAINT siparis_durumlari_kod_key UNIQUE (kod);


--
-- Name: siparis_durumlari siparis_durumlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durumlari
    ADD CONSTRAINT siparis_durumlari_pkey PRIMARY KEY (durum_id);


--
-- Name: siparis_durumlari siparis_durumlari_sira_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durumlari
    ADD CONSTRAINT siparis_durumlari_sira_no_key UNIQUE (sira_no);


--
-- Name: siparisler siparisler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_pkey PRIMARY KEY (siparis_id);


--
-- Name: siparisler siparisler_siparis_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_siparis_no_key UNIQUE (siparis_no);


--
-- Name: sistem_loglari sistem_loglari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sistem_loglari
    ADD CONSTRAINT sistem_loglari_pkey PRIMARY KEY (log_id);


--
-- Name: stok_bakiyeleri stok_bakiyeleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT stok_bakiyeleri_pkey PRIMARY KEY (stok_id);


--
-- Name: stok_hareketleri stok_hareketleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_pkey PRIMARY KEY (hareket_id);


--
-- Name: stok_rezervasyonlari stok_rezervasyonlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_rezervasyonlari
    ADD CONSTRAINT stok_rezervasyonlari_pkey PRIMARY KEY (rezervasyon_id);


--
-- Name: stok_sayim_detaylari stok_sayim_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT stok_sayim_detaylari_pkey PRIMARY KEY (sayim_detay_id);


--
-- Name: stok_sayimlari stok_sayimlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayimlari
    ADD CONSTRAINT stok_sayimlari_pkey PRIMARY KEY (sayim_id);


--
-- Name: stok_sayimlari stok_sayimlari_sayim_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayimlari
    ADD CONSTRAINT stok_sayimlari_sayim_no_key UNIQUE (sayim_no);


--
-- Name: teklif_detaylari teklif_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklif_detaylari
    ADD CONSTRAINT teklif_detaylari_pkey PRIMARY KEY (teklif_detay_id);


--
-- Name: teklifler teklifler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler
    ADD CONSTRAINT teklifler_pkey PRIMARY KEY (teklif_id);


--
-- Name: transfer_detaylari transfer_detaylari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_pkey PRIMARY KEY (transfer_detay_id);


--
-- Name: ulkeler ulkeler_iso_kodu_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ulkeler
    ADD CONSTRAINT ulkeler_iso_kodu_key UNIQUE (iso_kodu);


--
-- Name: ulkeler ulkeler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ulkeler
    ADD CONSTRAINT ulkeler_pkey PRIMARY KEY (ulke_id);


--
-- Name: adresler uq_adresler_adres_isletme; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.adresler
    ADD CONSTRAINT uq_adresler_adres_isletme UNIQUE (adres_id, isletme_id);


--
-- Name: banka_hesaplari uq_banka_hesaplari_hesap_isletme; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT uq_banka_hesaplari_hesap_isletme UNIQUE (banka_hesap_id, isletme_id);


--
-- Name: cari_hareketler uq_cari_hareketler_fatura_ters; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT uq_cari_hareketler_fatura_ters UNIQUE (fatura_id, ters_kayit_mi);


--
-- Name: cari_hareketler uq_cari_hareketler_odeme_ters; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT uq_cari_hareketler_odeme_ters UNIQUE (odeme_id, ters_kayit_mi);


--
-- Name: cari_risk_limitleri uq_cari_risk_taraflar; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri
    ADD CONSTRAINT uq_cari_risk_taraflar UNIQUE (alacakli_isletme_id, borclu_isletme_id);


--
-- Name: depo_bolgeleri uq_depo_bolgeleri_depo_kod; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_bolgeleri
    ADD CONSTRAINT uq_depo_bolgeleri_depo_kod UNIQUE (depo_id, kod);


--
-- Name: depo_lokasyonlari uq_depo_lokasyonlari_adres; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_lokasyonlari
    ADD CONSTRAINT uq_depo_lokasyonlari_adres UNIQUE (bolge_id, koridor, raf, kat, goz);


--
-- Name: doviz_kurlari uq_doviz_kurlari_pb_tarih; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.doviz_kurlari
    ADD CONSTRAINT uq_doviz_kurlari_pb_tarih UNIQUE (para_birimi_id, kur_tarihi);


--
-- Name: ilceler uq_ilceler_il_ad; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ilceler
    ADD CONSTRAINT uq_ilceler_il_ad UNIQUE (il_id, ad);


--
-- Name: iller uq_iller_ulke_ad; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.iller
    ADD CONSTRAINT uq_iller_ulke_ad UNIQUE (ulke_id, ad);


--
-- Name: isletme_subeleri uq_isletme_subeleri_kod; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletme_subeleri
    ADD CONSTRAINT uq_isletme_subeleri_kod UNIQUE (isletme_id, sube_kodu);


--
-- Name: parti_lotlar uq_parti_lotlar_lot_varyant; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar
    ADD CONSTRAINT uq_parti_lotlar_lot_varyant UNIQUE (lot_id, varyant_id);


--
-- Name: parti_lotlar uq_parti_lotlar_varyant_lot; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar
    ADD CONSTRAINT uq_parti_lotlar_varyant_lot UNIQUE (varyant_id, lot_no);


--
-- Name: siparis_detaylari uq_siparis_detaylari_detay_varyant; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari
    ADD CONSTRAINT uq_siparis_detaylari_detay_varyant UNIQUE (siparis_detay_id, varyant_id);


--
-- Name: stok_bakiyeleri uq_stok_bakiyeleri_varyant_lokasyon_lot; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT uq_stok_bakiyeleri_varyant_lokasyon_lot UNIQUE NULLS NOT DISTINCT (varyant_id, lokasyon_id, lot_id);


--
-- Name: stok_sayim_detaylari uq_stok_sayim_detaylari_satir; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT uq_stok_sayim_detaylari_satir UNIQUE NULLS NOT DISTINCT (sayim_id, lokasyon_id, varyant_id, lot_id);


--
-- Name: teklifler uq_teklifler_no_revizyon; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler
    ADD CONSTRAINT uq_teklifler_no_revizyon UNIQUE (teklif_no, revizyon_no);


--
-- Name: urun_birim_donusumleri uq_urun_birim_donusumleri_urun_birim; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri
    ADD CONSTRAINT uq_urun_birim_donusumleri_urun_birim UNIQUE (urun_id, birim_id);


--
-- Name: urun_varyantlari uq_urun_varyantlari_urun_ad; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT uq_urun_varyantlari_urun_ad UNIQUE (urun_id, varyant_adi);


--
-- Name: urunler uq_urunler_isletme_kod; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT uq_urunler_isletme_kod UNIQUE (tanimlayan_isletme_id, urun_kodu);


--
-- Name: urun_birim_donusumleri urun_birim_donusumleri_barkod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri
    ADD CONSTRAINT urun_birim_donusumleri_barkod_key UNIQUE (barkod);


--
-- Name: urun_birim_donusumleri urun_birim_donusumleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri
    ADD CONSTRAINT urun_birim_donusumleri_pkey PRIMARY KEY (donusum_id);


--
-- Name: urun_fiyat_gecmisi urun_fiyat_gecmisi_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_fiyat_gecmisi
    ADD CONSTRAINT urun_fiyat_gecmisi_pkey PRIMARY KEY (gecmis_id);


--
-- Name: urun_varyantlari urun_varyantlari_gtin_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT urun_varyantlari_gtin_key UNIQUE (gtin);


--
-- Name: urun_varyantlari urun_varyantlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT urun_varyantlari_pkey PRIMARY KEY (varyant_id);


--
-- Name: urun_varyantlari urun_varyantlari_sku_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT urun_varyantlari_sku_key UNIQUE (sku);


--
-- Name: urunler urunler_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_pkey PRIMARY KEY (urun_id);


--
-- Name: vergi_daireleri vergi_daireleri_daire_kodu_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_daireleri
    ADD CONSTRAINT vergi_daireleri_daire_kodu_key UNIQUE (daire_kodu);


--
-- Name: vergi_daireleri vergi_daireleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_daireleri
    ADD CONSTRAINT vergi_daireleri_pkey PRIMARY KEY (vergi_dairesi_id);


--
-- Name: vergi_oran_donemleri vergi_oran_donemleri_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_oran_donemleri
    ADD CONSTRAINT vergi_oran_donemleri_pkey PRIMARY KEY (donem_id);


--
-- Name: vergi_tanimlari vergi_tanimlari_kod_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_tanimlari
    ADD CONSTRAINT vergi_tanimlari_kod_key UNIQUE (kod);


--
-- Name: vergi_tanimlari vergi_tanimlari_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_tanimlari
    ADD CONSTRAINT vergi_tanimlari_pkey PRIMARY KEY (vergi_id);


--
-- Name: uq_isletme_subeleri_tek_merkez; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_isletme_subeleri_tek_merkez ON public.isletme_subeleri USING btree (isletme_id) WHERE merkez_mi;


--
-- Name: cari_risk_limitleri trg_audit_cari_risk_limitleri; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_cari_risk_limitleri AFTER DELETE OR UPDATE ON public.cari_risk_limitleri FOR EACH ROW EXECUTE FUNCTION public.fn_audit_log('risk_id');


--
-- Name: faturalar trg_audit_faturalar; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_faturalar AFTER DELETE OR UPDATE ON public.faturalar FOR EACH ROW EXECUTE FUNCTION public.fn_audit_log('fatura_id');


--
-- Name: musteri_ozel_fiyatlar trg_audit_musteri_ozel_fiyatlar; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_musteri_ozel_fiyatlar AFTER DELETE OR UPDATE ON public.musteri_ozel_fiyatlar FOR EACH ROW EXECUTE FUNCTION public.fn_audit_log('ozel_fiyat_id');


--
-- Name: siparisler trg_audit_siparisler; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_siparisler AFTER DELETE OR UPDATE ON public.siparisler FOR EACH ROW EXECUTE FUNCTION public.fn_audit_log('siparis_id');


--
-- Name: urun_varyantlari trg_audit_urun_varyantlari; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_audit_urun_varyantlari AFTER DELETE OR UPDATE ON public.urun_varyantlari FOR EACH ROW EXECUTE FUNCTION public.fn_audit_log('varyant_id');


--
-- Name: fatura_detaylari trg_belge_toplam; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_belge_toplam AFTER INSERT OR DELETE OR UPDATE ON public.fatura_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_belge_toplam();


--
-- Name: siparis_detaylari trg_belge_toplam; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_belge_toplam AFTER INSERT OR DELETE OR UPDATE ON public.siparis_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_belge_toplam();


--
-- Name: teklif_detaylari trg_belge_toplam; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_belge_toplam AFTER INSERT OR DELETE OR UPDATE ON public.teklif_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_belge_toplam();


--
-- Name: siparisler trg_cari_risk_kontrol; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_cari_risk_kontrol BEFORE INSERT OR UPDATE OF genel_toplam, alici_isletme_id, satici_isletme_id, para_birimi_id, durum_id ON public.siparisler FOR EACH ROW EXECUTE FUNCTION public.fn_cari_risk_kontrol();


--
-- Name: cari_hareketler trg_defter_degistirilemez; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_defter_degistirilemez BEFORE DELETE OR UPDATE ON public.cari_hareketler FOR EACH ROW EXECUTE FUNCTION public.fn_defter_degistirilemez();


--
-- Name: stok_hareketleri trg_defter_degistirilemez; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_defter_degistirilemez BEFORE DELETE OR UPDATE ON public.stok_hareketleri FOR EACH ROW EXECUTE FUNCTION public.fn_defter_degistirilemez();


--
-- Name: faturalar trg_fatura_onay_cari; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fatura_onay_cari AFTER UPDATE OF durum ON public.faturalar FOR EACH ROW EXECUTE FUNCTION public.fn_fatura_onay_cari();


--
-- Name: urun_varyantlari trg_fiyat_gecmisi; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_fiyat_gecmisi AFTER UPDATE OF liste_fiyati ON public.urun_varyantlari FOR EACH ROW EXECUTE FUNCTION public.fn_fiyat_gecmisi();


--
-- Name: irsaliye_detaylari trg_irsaliye_stok_cikis; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_irsaliye_stok_cikis AFTER INSERT ON public.irsaliye_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_irsaliye_stok();


--
-- Name: irsaliye_detaylari trg_irsaliye_stok_giris; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_irsaliye_stok_giris AFTER UPDATE OF teslim_alinan_miktar ON public.irsaliye_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_irsaliye_stok();


--
-- Name: kategoriler trg_kategori_dongu_engel; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_kategori_dongu_engel BEFORE INSERT OR UPDATE ON public.kategoriler FOR EACH ROW EXECUTE FUNCTION public.fn_kategori_dongu_engel();


--
-- Name: odemeler trg_odeme_cari; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_odeme_cari AFTER INSERT OR UPDATE OF durum ON public.odemeler FOR EACH ROW EXECUTE FUNCTION public.fn_odeme_cari();


--
-- Name: odeme_kapatmalari trg_odeme_kapatma_kontrol; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_odeme_kapatma_kontrol BEFORE INSERT OR UPDATE ON public.odeme_kapatmalari FOR EACH ROW EXECUTE FUNCTION public.fn_odeme_kapatma_kontrol();


--
-- Name: odemeler trg_odeme_kontrol; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_odeme_kontrol BEFORE INSERT OR UPDATE ON public.odemeler FOR EACH ROW EXECUTE FUNCTION public.fn_odeme_kontrol();


--
-- Name: stok_rezervasyonlari trg_rezervasyon_bakiye; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_rezervasyon_bakiye AFTER INSERT OR DELETE OR UPDATE ON public.stok_rezervasyonlari FOR EACH ROW EXECUTE FUNCTION public.fn_rezervasyon_bakiye();


--
-- Name: stok_sayimlari trg_sayim_onay; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sayim_onay AFTER UPDATE OF durum ON public.stok_sayimlari FOR EACH ROW EXECUTE FUNCTION public.fn_sayim_onay();


--
-- Name: irsaliye_detaylari trg_sevk_uygunluk; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sevk_uygunluk BEFORE INSERT ON public.irsaliye_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_sevk_uygunluk();


--
-- Name: siparisler trg_siparis_durum_tarihce; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_siparis_durum_tarihce AFTER UPDATE OF durum_id ON public.siparisler FOR EACH ROW WHEN ((old.durum_id IS DISTINCT FROM new.durum_id)) EXECUTE FUNCTION public.fn_siparis_durum_tarihce();


--
-- Name: siparisler trg_siparis_onay; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_siparis_onay AFTER UPDATE OF durum_id ON public.siparisler FOR EACH ROW WHEN ((old.durum_id IS DISTINCT FROM new.durum_id)) EXECUTE FUNCTION public.fn_siparis_onay();


--
-- Name: siparisler trg_siparis_onay_risk; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_siparis_onay_risk BEFORE UPDATE OF durum_id ON public.siparisler FOR EACH ROW WHEN ((old.durum_id IS DISTINCT FROM new.durum_id)) EXECUTE FUNCTION public.fn_siparis_onay_risk();


--
-- Name: stok_hareketleri trg_stok_hareket_bakiye; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_stok_hareket_bakiye AFTER INSERT ON public.stok_hareketleri FOR EACH ROW EXECUTE FUNCTION public.fn_stok_hareket_bakiye();


--
-- Name: depo_transferleri trg_transfer_hareket; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_transfer_hareket AFTER UPDATE OF durum ON public.depo_transferleri FOR EACH ROW EXECUTE FUNCTION public.fn_transfer_hareket();


--
-- Name: transfer_detaylari trg_transfer_kontrol; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_transfer_kontrol BEFORE INSERT OR UPDATE ON public.transfer_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_transfer_kontrol();


--
-- Name: adresler adresler_ilce_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.adresler
    ADD CONSTRAINT adresler_ilce_id_fkey FOREIGN KEY (ilce_id) REFERENCES public.ilceler(ilce_id);


--
-- Name: adresler adresler_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.adresler
    ADD CONSTRAINT adresler_isletme_id_fkey FOREIGN KEY (isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: banka_hesaplari banka_hesaplari_banka_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT banka_hesaplari_banka_id_fkey FOREIGN KEY (banka_id) REFERENCES public.bankalar(banka_id);


--
-- Name: banka_hesaplari banka_hesaplari_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT banka_hesaplari_isletme_id_fkey FOREIGN KEY (isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: banka_hesaplari banka_hesaplari_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.banka_hesaplari
    ADD CONSTRAINT banka_hesaplari_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: cari_risk_limitleri cari_risk_limitleri_alacakli_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri
    ADD CONSTRAINT cari_risk_limitleri_alacakli_isletme_id_fkey FOREIGN KEY (alacakli_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: cari_risk_limitleri cari_risk_limitleri_borclu_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri
    ADD CONSTRAINT cari_risk_limitleri_borclu_isletme_id_fkey FOREIGN KEY (borclu_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: cari_risk_limitleri cari_risk_limitleri_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_risk_limitleri
    ADD CONSTRAINT cari_risk_limitleri_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: cek_senetler cek_senetler_alacakli_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_alacakli_isletme_id_fkey FOREIGN KEY (alacakli_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: cek_senetler cek_senetler_banka_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_banka_id_fkey FOREIGN KEY (banka_id) REFERENCES public.bankalar(banka_id);


--
-- Name: cek_senetler cek_senetler_kesideci_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_kesideci_isletme_id_fkey FOREIGN KEY (kesideci_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: cek_senetler cek_senetler_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cek_senetler
    ADD CONSTRAINT cek_senetler_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: depo_bolgeleri depo_bolgeleri_depo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_bolgeleri
    ADD CONSTRAINT depo_bolgeleri_depo_id_fkey FOREIGN KEY (depo_id) REFERENCES public.depolar(depo_id);


--
-- Name: depo_lokasyonlari depo_lokasyonlari_bolge_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_lokasyonlari
    ADD CONSTRAINT depo_lokasyonlari_bolge_id_fkey FOREIGN KEY (bolge_id) REFERENCES public.depo_bolgeleri(bolge_id);


--
-- Name: depo_transferleri depo_transferleri_hedef_depo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_hedef_depo_id_fkey FOREIGN KEY (hedef_depo_id) REFERENCES public.depolar(depo_id);


--
-- Name: depo_transferleri depo_transferleri_kaynak_depo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_kaynak_depo_id_fkey FOREIGN KEY (kaynak_depo_id) REFERENCES public.depolar(depo_id);


--
-- Name: depo_transferleri depo_transferleri_onaylayan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_onaylayan_id_fkey FOREIGN KEY (onaylayan_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: depo_transferleri depo_transferleri_talep_eden_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depo_transferleri
    ADD CONSTRAINT depo_transferleri_talep_eden_id_fkey FOREIGN KEY (talep_eden_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: depolar depolar_sube_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.depolar
    ADD CONSTRAINT depolar_sube_id_fkey FOREIGN KEY (sube_id) REFERENCES public.isletme_subeleri(sube_id);


--
-- Name: doviz_kurlari doviz_kurlari_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.doviz_kurlari
    ADD CONSTRAINT doviz_kurlari_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: faturalar faturalar_alici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_alici_isletme_id_fkey FOREIGN KEY (alici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: faturalar faturalar_duzenleyen_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_duzenleyen_isletme_id_fkey FOREIGN KEY (duzenleyen_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: faturalar faturalar_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT faturalar_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: cari_hareketler fk_cari_hareketler_alacakli; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT fk_cari_hareketler_alacakli FOREIGN KEY (alacakli_isletme_id) REFERENCES public.isletmeler(isletme_id) ON DELETE RESTRICT;


--
-- Name: cari_hareketler fk_cari_hareketler_borclu; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT fk_cari_hareketler_borclu FOREIGN KEY (borclu_isletme_id) REFERENCES public.isletmeler(isletme_id) ON DELETE RESTRICT;


--
-- Name: cari_hareketler fk_cari_hareketler_fatura; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT fk_cari_hareketler_fatura FOREIGN KEY (fatura_id) REFERENCES public.faturalar(fatura_id) ON DELETE RESTRICT;


--
-- Name: cari_hareketler fk_cari_hareketler_odeme; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT fk_cari_hareketler_odeme FOREIGN KEY (odeme_id) REFERENCES public.odemeler(odeme_id) ON DELETE RESTRICT;


--
-- Name: cari_hareketler fk_cari_hareketler_para_birimi; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cari_hareketler
    ADD CONSTRAINT fk_cari_hareketler_para_birimi FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id) ON DELETE RESTRICT;


--
-- Name: fatura_detaylari fk_fatura_detaylari_fatura; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fatura_detaylari
    ADD CONSTRAINT fk_fatura_detaylari_fatura FOREIGN KEY (fatura_id) REFERENCES public.faturalar(fatura_id) ON DELETE RESTRICT;


--
-- Name: fatura_detaylari fk_fatura_detaylari_irsaliye_detay; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fatura_detaylari
    ADD CONSTRAINT fk_fatura_detaylari_irsaliye_detay FOREIGN KEY (irsaliye_detay_id) REFERENCES public.irsaliye_detaylari(irsaliye_detay_id) ON DELETE RESTRICT;


--
-- Name: faturalar fk_faturalar_alici_adres; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.faturalar
    ADD CONSTRAINT fk_faturalar_alici_adres FOREIGN KEY (fatura_adres_id, alici_isletme_id) REFERENCES public.adresler(adres_id, isletme_id);


--
-- Name: irsaliye_detaylari fk_irsaliye_detaylari_lot_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT fk_irsaliye_detaylari_lot_varyant FOREIGN KEY (lot_id, varyant_id) REFERENCES public.parti_lotlar(lot_id, varyant_id);


--
-- Name: irsaliye_detaylari fk_irsaliye_detaylari_siparis_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT fk_irsaliye_detaylari_siparis_varyant FOREIGN KEY (siparis_detay_id, varyant_id) REFERENCES public.siparis_detaylari(siparis_detay_id, varyant_id);


--
-- Name: irsaliyeler fk_irsaliyeler_teslimat_adres; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT fk_irsaliyeler_teslimat_adres FOREIGN KEY (teslimat_adres_id, alici_isletme_id) REFERENCES public.adresler(adres_id, isletme_id);


--
-- Name: isletme_subeleri fk_isletme_subeleri_adres_isletme; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletme_subeleri
    ADD CONSTRAINT fk_isletme_subeleri_adres_isletme FOREIGN KEY (adres_id, isletme_id) REFERENCES public.adresler(adres_id, isletme_id);


--
-- Name: odeme_kapatmalari fk_odeme_kapatmalari_fatura; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_kapatmalari
    ADD CONSTRAINT fk_odeme_kapatmalari_fatura FOREIGN KEY (fatura_id) REFERENCES public.faturalar(fatura_id) ON DELETE RESTRICT;


--
-- Name: odeme_kapatmalari fk_odeme_kapatmalari_odeme; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odeme_kapatmalari
    ADD CONSTRAINT fk_odeme_kapatmalari_odeme FOREIGN KEY (odeme_id) REFERENCES public.odemeler(odeme_id) ON DELETE RESTRICT;


--
-- Name: odemeler fk_odemeler_alan_banka; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT fk_odemeler_alan_banka FOREIGN KEY (alan_banka_hesap_id, alan_isletme_id) REFERENCES public.banka_hesaplari(banka_hesap_id, isletme_id);


--
-- Name: odemeler fk_odemeler_odeyen_banka; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT fk_odemeler_odeyen_banka FOREIGN KEY (odeyen_banka_hesap_id, odeyen_isletme_id) REFERENCES public.banka_hesaplari(banka_hesap_id, isletme_id);


--
-- Name: siparisler fk_siparisler_fatura_adres; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT fk_siparisler_fatura_adres FOREIGN KEY (fatura_adres_id, alici_isletme_id) REFERENCES public.adresler(adres_id, isletme_id);


--
-- Name: siparisler fk_siparisler_teslimat_adres; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT fk_siparisler_teslimat_adres FOREIGN KEY (teslimat_adres_id, alici_isletme_id) REFERENCES public.adresler(adres_id, isletme_id);


--
-- Name: stok_bakiyeleri fk_stok_bakiyeleri_lot_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT fk_stok_bakiyeleri_lot_varyant FOREIGN KEY (lot_id, varyant_id) REFERENCES public.parti_lotlar(lot_id, varyant_id);


--
-- Name: stok_hareketleri fk_stok_hareketleri_lot_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT fk_stok_hareketleri_lot_varyant FOREIGN KEY (lot_id, varyant_id) REFERENCES public.parti_lotlar(lot_id, varyant_id);


--
-- Name: stok_sayim_detaylari fk_stok_sayim_detaylari_lot_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT fk_stok_sayim_detaylari_lot_varyant FOREIGN KEY (lot_id, varyant_id) REFERENCES public.parti_lotlar(lot_id, varyant_id);


--
-- Name: transfer_detaylari fk_transfer_detaylari_lot_varyant; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT fk_transfer_detaylari_lot_varyant FOREIGN KEY (lot_id, varyant_id) REFERENCES public.parti_lotlar(lot_id, varyant_id);


--
-- Name: ilceler ilceler_il_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ilceler
    ADD CONSTRAINT ilceler_il_id_fkey FOREIGN KEY (il_id) REFERENCES public.iller(il_id);


--
-- Name: iller iller_ulke_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.iller
    ADD CONSTRAINT iller_ulke_id_fkey FOREIGN KEY (ulke_id) REFERENCES public.ulkeler(ulke_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_birim_id_fkey FOREIGN KEY (birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_hedef_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_hedef_lokasyon_id_fkey FOREIGN KEY (hedef_lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_irsaliye_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_irsaliye_id_fkey FOREIGN KEY (irsaliye_id) REFERENCES public.irsaliyeler(irsaliye_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_kaynak_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_kaynak_lokasyon_id_fkey FOREIGN KEY (kaynak_lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: irsaliye_detaylari irsaliye_detaylari_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliye_detaylari
    ADD CONSTRAINT irsaliye_detaylari_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: irsaliyeler irsaliyeler_alici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_alici_isletme_id_fkey FOREIGN KEY (alici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: irsaliyeler irsaliyeler_gonderen_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_gonderen_isletme_id_fkey FOREIGN KEY (gonderen_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: irsaliyeler irsaliyeler_sevkiyat_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.irsaliyeler
    ADD CONSTRAINT irsaliyeler_sevkiyat_id_fkey FOREIGN KEY (sevkiyat_id) REFERENCES public.sevkiyatlar(sevkiyat_id);


--
-- Name: isletme_subeleri isletme_subeleri_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletme_subeleri
    ADD CONSTRAINT isletme_subeleri_isletme_id_fkey FOREIGN KEY (isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: isletmeler isletmeler_vergi_dairesi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.isletmeler
    ADD CONSTRAINT isletmeler_vergi_dairesi_id_fkey FOREIGN KEY (vergi_dairesi_id) REFERENCES public.vergi_daireleri(vergi_dairesi_id);


--
-- Name: kasalar kasalar_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar
    ADD CONSTRAINT kasalar_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: kasalar kasalar_sorumlu_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar
    ADD CONSTRAINT kasalar_sorumlu_id_fkey FOREIGN KEY (sorumlu_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: kasalar kasalar_sube_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kasalar
    ADD CONSTRAINT kasalar_sube_id_fkey FOREIGN KEY (sube_id) REFERENCES public.isletme_subeleri(sube_id);


--
-- Name: kategoriler kategoriler_ust_kategori_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kategoriler
    ADD CONSTRAINT kategoriler_ust_kategori_id_fkey FOREIGN KEY (ust_kategori_id) REFERENCES public.kategoriler(kategori_id);


--
-- Name: kullanici_rolleri kullanici_rolleri_atayan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanici_rolleri
    ADD CONSTRAINT kullanici_rolleri_atayan_id_fkey FOREIGN KEY (atayan_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: kullanici_rolleri kullanici_rolleri_kullanici_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanici_rolleri
    ADD CONSTRAINT kullanici_rolleri_kullanici_id_fkey FOREIGN KEY (kullanici_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: kullanici_rolleri kullanici_rolleri_rol_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanici_rolleri
    ADD CONSTRAINT kullanici_rolleri_rol_id_fkey FOREIGN KEY (rol_id) REFERENCES public.roller(rol_id);


--
-- Name: kullanicilar kullanicilar_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.kullanicilar
    ADD CONSTRAINT kullanicilar_isletme_id_fkey FOREIGN KEY (isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: markalar markalar_mensei_ulke_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.markalar
    ADD CONSTRAINT markalar_mensei_ulke_id_fkey FOREIGN KEY (mensei_ulke_id) REFERENCES public.ulkeler(ulke_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_alici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_alici_isletme_id_fkey FOREIGN KEY (alici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_birim_id_fkey FOREIGN KEY (birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_satici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_satici_isletme_id_fkey FOREIGN KEY (satici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: musteri_ozel_fiyatlar musteri_ozel_fiyatlar_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.musteri_ozel_fiyatlar
    ADD CONSTRAINT musteri_ozel_fiyatlar_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: odemeler odemeler_alan_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_alan_isletme_id_fkey FOREIGN KEY (alan_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: odemeler odemeler_alan_kasa_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_alan_kasa_id_fkey FOREIGN KEY (alan_kasa_id) REFERENCES public.kasalar(kasa_id);


--
-- Name: odemeler odemeler_cek_senet_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_cek_senet_id_fkey FOREIGN KEY (cek_senet_id) REFERENCES public.cek_senetler(cek_senet_id);


--
-- Name: odemeler odemeler_odeyen_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_odeyen_isletme_id_fkey FOREIGN KEY (odeyen_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: odemeler odemeler_odeyen_kasa_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_odeyen_kasa_id_fkey FOREIGN KEY (odeyen_kasa_id) REFERENCES public.kasalar(kasa_id);


--
-- Name: odemeler odemeler_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: odemeler odemeler_yontem_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.odemeler
    ADD CONSTRAINT odemeler_yontem_id_fkey FOREIGN KEY (yontem_id) REFERENCES public.odeme_yontemleri(yontem_id);


--
-- Name: parti_lotlar parti_lotlar_tedarikci_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar
    ADD CONSTRAINT parti_lotlar_tedarikci_isletme_id_fkey FOREIGN KEY (tedarikci_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: parti_lotlar parti_lotlar_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parti_lotlar
    ADD CONSTRAINT parti_lotlar_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: sevkiyatlar sevkiyatlar_tasiyici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sevkiyatlar
    ADD CONSTRAINT sevkiyatlar_tasiyici_isletme_id_fkey FOREIGN KEY (tasiyici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: siparis_detaylari siparis_detaylari_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari
    ADD CONSTRAINT siparis_detaylari_birim_id_fkey FOREIGN KEY (birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: siparis_detaylari siparis_detaylari_siparis_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari
    ADD CONSTRAINT siparis_detaylari_siparis_id_fkey FOREIGN KEY (siparis_id) REFERENCES public.siparisler(siparis_id);


--
-- Name: siparis_detaylari siparis_detaylari_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_detaylari
    ADD CONSTRAINT siparis_detaylari_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: siparis_durum_tarihcesi siparis_durum_tarihcesi_eski_durum_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi
    ADD CONSTRAINT siparis_durum_tarihcesi_eski_durum_id_fkey FOREIGN KEY (eski_durum_id) REFERENCES public.siparis_durumlari(durum_id);


--
-- Name: siparis_durum_tarihcesi siparis_durum_tarihcesi_kullanici_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi
    ADD CONSTRAINT siparis_durum_tarihcesi_kullanici_id_fkey FOREIGN KEY (kullanici_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: siparis_durum_tarihcesi siparis_durum_tarihcesi_siparis_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi
    ADD CONSTRAINT siparis_durum_tarihcesi_siparis_id_fkey FOREIGN KEY (siparis_id) REFERENCES public.siparisler(siparis_id);


--
-- Name: siparis_durum_tarihcesi siparis_durum_tarihcesi_yeni_durum_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparis_durum_tarihcesi
    ADD CONSTRAINT siparis_durum_tarihcesi_yeni_durum_id_fkey FOREIGN KEY (yeni_durum_id) REFERENCES public.siparis_durumlari(durum_id);


--
-- Name: siparisler siparisler_alici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_alici_isletme_id_fkey FOREIGN KEY (alici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: siparisler siparisler_durum_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_durum_id_fkey FOREIGN KEY (durum_id) REFERENCES public.siparis_durumlari(durum_id);


--
-- Name: siparisler siparisler_olusturan_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_olusturan_id_fkey FOREIGN KEY (olusturan_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: siparisler siparisler_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: siparisler siparisler_satici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_satici_isletme_id_fkey FOREIGN KEY (satici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: siparisler siparisler_teklif_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.siparisler
    ADD CONSTRAINT siparisler_teklif_id_fkey FOREIGN KEY (teklif_id) REFERENCES public.teklifler(teklif_id);


--
-- Name: sistem_loglari sistem_loglari_kullanici_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sistem_loglari
    ADD CONSTRAINT sistem_loglari_kullanici_id_fkey FOREIGN KEY (kullanici_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: stok_bakiyeleri stok_bakiyeleri_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT stok_bakiyeleri_lokasyon_id_fkey FOREIGN KEY (lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: stok_bakiyeleri stok_bakiyeleri_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT stok_bakiyeleri_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: stok_bakiyeleri stok_bakiyeleri_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_bakiyeleri
    ADD CONSTRAINT stok_bakiyeleri_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: stok_hareketleri stok_hareketleri_hareket_tipi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_hareket_tipi_id_fkey FOREIGN KEY (hareket_tipi_id) REFERENCES public.hareket_tipleri(hareket_tipi_id);


--
-- Name: stok_hareketleri stok_hareketleri_irsaliye_detay_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_irsaliye_detay_id_fkey FOREIGN KEY (irsaliye_detay_id) REFERENCES public.irsaliye_detaylari(irsaliye_detay_id);


--
-- Name: stok_hareketleri stok_hareketleri_kullanici_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_kullanici_id_fkey FOREIGN KEY (kullanici_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: stok_hareketleri stok_hareketleri_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_lokasyon_id_fkey FOREIGN KEY (lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: stok_hareketleri stok_hareketleri_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: stok_hareketleri stok_hareketleri_sayim_detay_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_sayim_detay_id_fkey FOREIGN KEY (sayim_detay_id) REFERENCES public.stok_sayim_detaylari(sayim_detay_id);


--
-- Name: stok_hareketleri stok_hareketleri_transfer_detay_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_transfer_detay_id_fkey FOREIGN KEY (transfer_detay_id) REFERENCES public.transfer_detaylari(transfer_detay_id);


--
-- Name: stok_hareketleri stok_hareketleri_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_hareketleri
    ADD CONSTRAINT stok_hareketleri_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: stok_rezervasyonlari stok_rezervasyonlari_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_rezervasyonlari
    ADD CONSTRAINT stok_rezervasyonlari_lokasyon_id_fkey FOREIGN KEY (lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: stok_rezervasyonlari stok_rezervasyonlari_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_rezervasyonlari
    ADD CONSTRAINT stok_rezervasyonlari_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: stok_rezervasyonlari stok_rezervasyonlari_siparis_detay_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_rezervasyonlari
    ADD CONSTRAINT stok_rezervasyonlari_siparis_detay_id_fkey FOREIGN KEY (siparis_detay_id) REFERENCES public.siparis_detaylari(siparis_detay_id);


--
-- Name: stok_sayim_detaylari stok_sayim_detaylari_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT stok_sayim_detaylari_lokasyon_id_fkey FOREIGN KEY (lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: stok_sayim_detaylari stok_sayim_detaylari_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT stok_sayim_detaylari_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: stok_sayim_detaylari stok_sayim_detaylari_sayim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT stok_sayim_detaylari_sayim_id_fkey FOREIGN KEY (sayim_id) REFERENCES public.stok_sayimlari(sayim_id);


--
-- Name: stok_sayim_detaylari stok_sayim_detaylari_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayim_detaylari
    ADD CONSTRAINT stok_sayim_detaylari_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: stok_sayimlari stok_sayimlari_depo_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayimlari
    ADD CONSTRAINT stok_sayimlari_depo_id_fkey FOREIGN KEY (depo_id) REFERENCES public.depolar(depo_id);


--
-- Name: stok_sayimlari stok_sayimlari_sorumlu_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stok_sayimlari
    ADD CONSTRAINT stok_sayimlari_sorumlu_id_fkey FOREIGN KEY (sorumlu_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: teklif_detaylari teklif_detaylari_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklif_detaylari
    ADD CONSTRAINT teklif_detaylari_birim_id_fkey FOREIGN KEY (birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: teklif_detaylari teklif_detaylari_teklif_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklif_detaylari
    ADD CONSTRAINT teklif_detaylari_teklif_id_fkey FOREIGN KEY (teklif_id) REFERENCES public.teklifler(teklif_id);


--
-- Name: teklif_detaylari teklif_detaylari_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklif_detaylari
    ADD CONSTRAINT teklif_detaylari_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: teklifler teklifler_alici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler
    ADD CONSTRAINT teklifler_alici_isletme_id_fkey FOREIGN KEY (alici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: teklifler teklifler_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler
    ADD CONSTRAINT teklifler_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: teklifler teklifler_satici_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.teklifler
    ADD CONSTRAINT teklifler_satici_isletme_id_fkey FOREIGN KEY (satici_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: transfer_detaylari transfer_detaylari_hedef_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_hedef_lokasyon_id_fkey FOREIGN KEY (hedef_lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: transfer_detaylari transfer_detaylari_kaynak_lokasyon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_kaynak_lokasyon_id_fkey FOREIGN KEY (kaynak_lokasyon_id) REFERENCES public.depo_lokasyonlari(lokasyon_id);


--
-- Name: transfer_detaylari transfer_detaylari_lot_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_lot_id_fkey FOREIGN KEY (lot_id) REFERENCES public.parti_lotlar(lot_id);


--
-- Name: transfer_detaylari transfer_detaylari_transfer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_transfer_id_fkey FOREIGN KEY (transfer_id) REFERENCES public.depo_transferleri(transfer_id);


--
-- Name: transfer_detaylari transfer_detaylari_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transfer_detaylari
    ADD CONSTRAINT transfer_detaylari_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: ulkeler ulkeler_varsayilan_pb_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ulkeler
    ADD CONSTRAINT ulkeler_varsayilan_pb_id_fkey FOREIGN KEY (varsayilan_pb_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: urun_birim_donusumleri urun_birim_donusumleri_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri
    ADD CONSTRAINT urun_birim_donusumleri_birim_id_fkey FOREIGN KEY (birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: urun_birim_donusumleri urun_birim_donusumleri_urun_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_birim_donusumleri
    ADD CONSTRAINT urun_birim_donusumleri_urun_id_fkey FOREIGN KEY (urun_id) REFERENCES public.urunler(urun_id);


--
-- Name: urun_fiyat_gecmisi urun_fiyat_gecmisi_degistiren_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_fiyat_gecmisi
    ADD CONSTRAINT urun_fiyat_gecmisi_degistiren_id_fkey FOREIGN KEY (degistiren_id) REFERENCES public.kullanicilar(kullanici_id);


--
-- Name: urun_fiyat_gecmisi urun_fiyat_gecmisi_varyant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_fiyat_gecmisi
    ADD CONSTRAINT urun_fiyat_gecmisi_varyant_id_fkey FOREIGN KEY (varyant_id) REFERENCES public.urun_varyantlari(varyant_id);


--
-- Name: urun_varyantlari urun_varyantlari_para_birimi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT urun_varyantlari_para_birimi_id_fkey FOREIGN KEY (para_birimi_id) REFERENCES public.para_birimleri(para_birimi_id);


--
-- Name: urun_varyantlari urun_varyantlari_urun_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urun_varyantlari
    ADD CONSTRAINT urun_varyantlari_urun_id_fkey FOREIGN KEY (urun_id) REFERENCES public.urunler(urun_id);


--
-- Name: urunler urunler_kategori_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_kategori_id_fkey FOREIGN KEY (kategori_id) REFERENCES public.kategoriler(kategori_id);


--
-- Name: urunler urunler_kdv_vergi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_kdv_vergi_id_fkey FOREIGN KEY (kdv_vergi_id) REFERENCES public.vergi_tanimlari(vergi_id);


--
-- Name: urunler urunler_marka_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_marka_id_fkey FOREIGN KEY (marka_id) REFERENCES public.markalar(marka_id);


--
-- Name: urunler urunler_tanimlayan_isletme_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_tanimlayan_isletme_id_fkey FOREIGN KEY (tanimlayan_isletme_id) REFERENCES public.isletmeler(isletme_id);


--
-- Name: urunler urunler_temel_birim_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.urunler
    ADD CONSTRAINT urunler_temel_birim_id_fkey FOREIGN KEY (temel_birim_id) REFERENCES public.birimler(birim_id);


--
-- Name: vergi_daireleri vergi_daireleri_il_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_daireleri
    ADD CONSTRAINT vergi_daireleri_il_id_fkey FOREIGN KEY (il_id) REFERENCES public.iller(il_id);


--
-- Name: vergi_oran_donemleri vergi_oran_donemleri_vergi_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vergi_oran_donemleri
    ADD CONSTRAINT vergi_oran_donemleri_vergi_id_fkey FOREIGN KEY (vergi_id) REFERENCES public.vergi_tanimlari(vergi_id);


--
-- Name: mv_satis_karlilik; Type: MATERIALIZED VIEW DATA; Schema: public; Owner: -
--

REFRESH MATERIALIZED VIEW public.mv_satis_karlilik;


--
-- PostgreSQL database dump complete
--


