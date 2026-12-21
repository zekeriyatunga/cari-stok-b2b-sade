-- Fonksiyon: fn_efektif_birim_fiyat(satici, alici, varyant, birim, miktar, tarih)
-- Modül: M5 Fiyat | Sahibi: Yoldas
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "fn_efektif_birim_fiyat"
-- Gereksinim: 25, 26, 28, 36 numaralı tablolar ve fn_birim_cevir.
--
-- Alıcının o gün o ürün için ödeyeceği birim fiyatı iki katmanda bulur:
--   1) o tarihte geçerli müşteriye özel fiyat (Musteri_Ozel_Fiyatlar)
--   2) varyantın liste fiyatı (Urun_Varyantlari.liste_fiyati)
-- p_miktar imzada korunur; birim çevrilirken temel birimdeki miktarı hesaplamak için kullanılır.
-- İstenen birim temel birim değilse ve o birimde fiyat bulunamazsa aynı arama temel birimde
-- (miktar temel birime çevrilerek) yapılır, bulunan fiyat birim çarpanıyla çevrilir.

CREATE OR REPLACE FUNCTION fn_efektif_birim_fiyat(
    p_satici_id INT,
    p_alici_id INT,
    p_varyant_id INT,
    p_birim_id INT,
    p_miktar NUMERIC,
    p_tarih DATE DEFAULT CURRENT_DATE
)
RETURNS NUMERIC
LANGUAGE plpgsql
STABLE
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
