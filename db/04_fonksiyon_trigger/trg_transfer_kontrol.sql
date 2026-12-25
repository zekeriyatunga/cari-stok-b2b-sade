CREATE OR REPLACE FUNCTION fn_transfer_kontrol()
RETURNS trigger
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

CREATE TRIGGER trg_transfer_kontrol
BEFORE INSERT OR UPDATE ON Transfer_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_transfer_kontrol();
