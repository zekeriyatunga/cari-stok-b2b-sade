CREATE OR REPLACE PROCEDURE sp_irsaliyelerden_fatura_kes(
    IN p_irsaliye_idler INT[],
    IN p_kesim_tarihi DATE DEFAULT CURRENT_DATE,
    IN p_vade_gun INT DEFAULT 30,
    INOUT p_fatura_id INT DEFAULT NULL
)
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
