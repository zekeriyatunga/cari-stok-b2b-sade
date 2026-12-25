-- Tetikleyici: trg_rezervasyon_bakiye
-- Modül: M8 Sipariş ve rezervasyon | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_rezervasyon_bakiye"
-- Gereksinim: 47, 57 ve 60 numaralı tablolar.
--
-- Stok_Rezervasyonlari değişince ilgili Stok_Bakiyeleri satırının rezerve_miktar değerini
-- AKTIF rezervasyonların toplamından yeniden hesaplar. Anahtar (varyant, lokasyon, lot):
-- varyant rezervasyonda tutulmaz, sipariş kaleminden okunur.
-- Toplam artırıp azaltmak yerine yeniden hesaplanır; böylece SEVK/IPTAL geçişi, miktar
-- düzeltmesi ya da satır silme hep aynı yoldan doğru sonuca gider.
-- Rezerve miktar fiziksel miktarı aşarsa Stok_Bakiyeleri'nin CHECK kısıtı işlemi geri alır.
-- Rezervasyon fiziksel stoku azaltmaz; stok yalnızca sevk anında stok hareketiyle düşer.

CREATE OR REPLACE FUNCTION fn_rezervasyon_bakiye_yaz(
    p_siparis_detay_id INT,
    p_lokasyon_id INT,
    p_lot_id INT,
    p_bakiye_zorunlu BOOLEAN
)
RETURNS void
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

CREATE OR REPLACE FUNCTION fn_rezervasyon_bakiye()
RETURNS trigger
LANGUAGE plpgsql
-- Uygulama rolünün Stok_Bakiyeleri'ne yazma yetkisi yok (db/05_yetkiler); bakiyeyi fonksiyon sahibinin yetkisi yazar
SECURITY DEFINER
SET search_path = public, pg_temp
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

CREATE TRIGGER trg_rezervasyon_bakiye
AFTER INSERT OR UPDATE OR DELETE ON Stok_Rezervasyonlari
FOR EACH ROW
EXECUTE FUNCTION fn_rezervasyon_bakiye();
