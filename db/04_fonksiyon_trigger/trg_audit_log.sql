-- Tetikleyici: trg_audit_log
-- Modül: M14 Denetim | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_audit_log"
-- Gereksinim: 28, 36, 56, 79, 93 ve 95 numaralı tablolar.
--
-- Tek bir tetikleyici fonksiyonu beş kritik tabloya (Siparisler, Faturalar, Urun_Varyantlari,
-- Musteri_Ozel_Fiyatlar, Cari_Risk_Limitleri) AFTER UPDATE OR DELETE olarak bağlanır.
-- Eski ve yeni satırları JSONB olarak Sistem_Loglari tablosuna yazar.
-- Birincil anahtar sütun adı her tetikleyici tanımında TG_ARGV[0] parametresiyle verilir.

CREATE OR REPLACE FUNCTION fn_audit_log()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Sistem_Loglari'na doğrudan yazma yetkisi yok (db/05_yetkiler)
SECURITY DEFINER
SET search_path = public, pg_temp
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

CREATE TRIGGER trg_audit_siparisler
AFTER UPDATE OR DELETE ON Siparisler
FOR EACH ROW
EXECUTE FUNCTION fn_audit_log('siparis_id');

CREATE TRIGGER trg_audit_faturalar
AFTER UPDATE OR DELETE ON Faturalar
FOR EACH ROW
EXECUTE FUNCTION fn_audit_log('fatura_id');

CREATE TRIGGER trg_audit_urun_varyantlari
AFTER UPDATE OR DELETE ON Urun_Varyantlari
FOR EACH ROW
EXECUTE FUNCTION fn_audit_log('varyant_id');

CREATE TRIGGER trg_audit_musteri_ozel_fiyatlar
AFTER UPDATE OR DELETE ON Musteri_Ozel_Fiyatlar
FOR EACH ROW
EXECUTE FUNCTION fn_audit_log('ozel_fiyat_id');

CREATE TRIGGER trg_audit_cari_risk_limitleri
AFTER UPDATE OR DELETE ON Cari_Risk_Limitleri
FOR EACH ROW
EXECUTE FUNCTION fn_audit_log('risk_id');
