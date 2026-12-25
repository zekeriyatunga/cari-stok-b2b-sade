-- Tetikleyici: trg_sevk_uygunluk
-- Modül: M9 Lojistik ve irsaliye | Sahibi: Bugra
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "trg_sevk_uygunluk"
-- Gereksinim: 20, 25, 28, 44, 57, 64 ve 65 numaralı tablolar.
--
-- Irsaliye_Detaylari BEFORE INSERT üzerinde sevkiyat uygunluk kurallarını denetler:
--   1) Kategori lot_zorunlu_mu = TRUE iken lot boş olamaz.
--   2) Kategori skt_zorunlu_mu = TRUE iken lotun son kullanma tarihi boş olamaz.
--   3) Lotun kalite_durumu 'ONAYLI' olmalıdır (KARANTINA veya RED sevk edilemez).
--   4) Lotun son kullanma tarihi geçmiş olamaz.
--   5) Aynı sipariş kaleminin toplam sevk miktarı (iptal ve iade hariç) sipariş miktarını aşamaz.

CREATE OR REPLACE FUNCTION fn_sevk_uygunluk()
RETURNS trigger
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

CREATE TRIGGER trg_sevk_uygunluk
BEFORE INSERT ON Irsaliye_Detaylari
FOR EACH ROW
EXECUTE FUNCTION fn_sevk_uygunluk();
