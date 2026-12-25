-- =====================================================================
-- Modül   : M13 Finans ve Cari (Em-12)
-- Dosya   : trg_cari_risk_kontrol.sql
-- Açıklama: Siparisler BEFORE INSERT OR UPDATE tetikleyicisi.
--           siparis_engelle_mi = TRUE olan risk limiti varsa,
--           (mevcut cari bakiye + sipariş genel_toplam) > toplam_limit
--           olduğunda işlemi engeller.
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_cari_risk_kontrol()
RETURNS TRIGGER AS $$
DECLARE
    v_toplam_limit   NUMERIC(16,2);
    v_engelle_mi     BOOLEAN;
    v_mevcut_bakiye  NUMERIC(15,2);
    v_yeni_bakiye    NUMERIC(15,2);
BEGIN
    -- İlgili satıcı (alacaklı) - alıcı (borçlu) çifti için risk limitini al
    SELECT toplam_limit, siparis_engelle_mi
      INTO v_toplam_limit, v_engelle_mi
      FROM Cari_Risk_Limitleri
     WHERE alacakli_isletme_id = NEW.satici_isletme_id
       AND borclu_isletme_id   = NEW.alici_isletme_id
       AND para_birimi_id      = NEW.para_birimi_id;

    -- Limit tanımlı değilse veya engelleme kapalıysa izin ver
    IF NOT FOUND OR NOT COALESCE(v_engelle_mi, FALSE) THEN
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
        RAISE EXCEPTION 'Cari risk limiti aşıldı: Mevcut bakiye (%) + sipariş tutarı (%) = %, toplam limit = %.',
            v_mevcut_bakiye, COALESCE(NEW.genel_toplam, 0.00), v_yeni_bakiye, v_toplam_limit;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_cari_risk_kontrol ON Siparisler;

CREATE TRIGGER trg_cari_risk_kontrol
    BEFORE INSERT OR UPDATE OF genel_toplam, alici_isletme_id, satici_isletme_id, para_birimi_id
    ON Siparisler
    FOR EACH ROW
    EXECUTE FUNCTION fn_cari_risk_kontrol();