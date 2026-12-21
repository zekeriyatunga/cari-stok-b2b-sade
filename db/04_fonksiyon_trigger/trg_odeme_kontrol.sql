-- Tetikleyici: trg_odeme_kontrol
-- Modül: M13 Finans ve cari | Sahibi: Emin
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_odeme_kontrol"
-- Gereksinim: 13, 84, 85, 86, 87 ve 88 numaralı tablolar.
--
-- Odemeler BEFORE INSERT/UPDATE, üç kuralı CHECK'in yapamadığı yerde (başka tabloya bakarak) uygular:
--   a) Ödeme yöntemi çek/senet gerektiriyorsa cek_senet_id dolu, gerektirmiyorsa boş olmalı.
--   b) Kasa kullanılmışsa kasa, şubesi üzerinden ödeyen (veya alan) işletmeye ait olmalı.
--      Banka hesabının sahibini bileşik FK zaten denetler; kasa için bileşik FK kurulamaz,
--      çünkü Kasalar'da isletme_id yok (kasa -> şube -> işletme).
--   c) Seçilen kasa ve banka hesabının para birimi ödemenin para birimiyle aynı olmalı.
-- Kasa bakiyesinin eksiye düşmesi burada denetlenmez.

CREATE OR REPLACE FUNCTION fn_odeme_kontrol()
RETURNS trigger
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

CREATE TRIGGER trg_odeme_kontrol
BEFORE INSERT OR UPDATE ON Odemeler
FOR EACH ROW
EXECUTE FUNCTION fn_odeme_kontrol();
