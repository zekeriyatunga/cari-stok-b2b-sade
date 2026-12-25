CREATE OR REPLACE PROCEDURE sp_odeme_kaydet(
    IN p_odeyen_id INT,
    IN p_alan_id INT,
    IN p_yontem_id INT,
    IN p_para_birimi_id INT,
    IN p_tutar NUMERIC,
    IN p_odeme_tarihi DATE DEFAULT CURRENT_DATE,
    IN p_fatura_idler INT[] DEFAULT NULL,
    IN p_kapatma_tutarlari NUMERIC[] DEFAULT NULL,
    IN p_odeyen_kasa_id INT DEFAULT NULL,
    IN p_odeyen_banka_hesap_id INT DEFAULT NULL,
    IN p_alan_kasa_id INT DEFAULT NULL,
    IN p_alan_banka_hesap_id INT DEFAULT NULL,
    IN p_cek_senet_id INT DEFAULT NULL,
    IN p_dekont_no VARCHAR DEFAULT NULL,
    INOUT p_odeme_id INT DEFAULT NULL
)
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
