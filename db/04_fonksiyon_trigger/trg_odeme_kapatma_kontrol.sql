-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-11 / Yoldaş revizyonu)
-- Dosya   : trg_odeme_kapatma_kontrol.sql
-- Açıklama: Odeme_Kapatmalari BEFORE INSERT OR UPDATE tetikleyicisi.
--           1) İptal edilmiş ödeme kapatma hesabına dahil edilmez.
--           2) Ödemenin toplam kapatma tutarı ödeme tutarını aşamaz.
--           3) Faturanın toplam kapatma tutarı genel_toplam'ı aşamaz.
--           4) Taraflar uyumlu olmalıdır (ödeyen = fatura alıcısı, alan = düzenleyen).
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_odeme_kapatma_kontrol()
RETURNS TRIGGER AS $$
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
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_odeme_kapatma_kontrol ON Odeme_Kapatmalari;

CREATE TRIGGER trg_odeme_kapatma_kontrol
    BEFORE INSERT OR UPDATE ON Odeme_Kapatmalari
    FOR EACH ROW
    EXECUTE FUNCTION fn_odeme_kapatma_kontrol();
