"""Sipariş ekranları: liste, yeni sipariş ve sipariş detayı.

Kullanıcı yalnızca kendi işletmesinin alıcı ya da satıcı olduğu siparişleri görür; her sorguda
session'daki isletme_id parametre olarak verilir. Fiyat ve KDV veritabanı fonksiyonlarından gelir,
sipariş toplamını trg_belge_toplam hesaplar; uygulama tutar hesaplamaz.
"""
from decimal import Decimal, InvalidOperation

import psycopg2
from flask import Blueprint, abort, flash, redirect, render_template, request, session, url_for

from app.db import istek_baglantisi
from app.ortak import giris_gerekli, veritabani_mesaji

siparis_bp = Blueprint("siparis", __name__, url_prefix="/siparisler")

KALEM_SAYISI = 5


class FormHatasi(ValueError):
    """Kullanıcıya olduğu gibi gösterilecek form hatası."""


@siparis_bp.route("/")
@giris_gerekli
def liste():
    with istek_baglantisi().cursor() as cur:
        cur.execute(
            """
            SELECT s.siparis_id, s.siparis_no, s.siparis_tarihi,
                   CASE WHEN s.alici_isletme_id = %(isletme)s THEN 'Alış' ELSE 'Satış' END AS yon,
                   k.unvan AS karsi_taraf, d.ad AS durum, s.genel_toplam, p.kod_iso
              FROM Siparisler s
              JOIN Isletmeler k ON k.isletme_id = CASE WHEN s.alici_isletme_id = %(isletme)s
                                                       THEN s.satici_isletme_id ELSE s.alici_isletme_id END
              JOIN Siparis_Durumlari d ON d.durum_id = s.durum_id
              JOIN Para_Birimleri p ON p.para_birimi_id = s.para_birimi_id
             WHERE %(isletme)s IN (s.alici_isletme_id, s.satici_isletme_id)
             ORDER BY s.siparis_tarihi DESC, s.siparis_id DESC
            """,
            {"isletme": session["isletme_id"]},
        )
        siparisler = cur.fetchall()
    return render_template("siparis_liste.html", siparisler=siparisler)


def _form_secenekleri(cur):
    isletme = session["isletme_id"]
    cur.execute(
        """
        SELECT isletme_id, unvan FROM Isletmeler
         WHERE isletme_tipi IN ('SATICI', 'HER_IKISI') AND aktif_mi AND isletme_id <> %s
         ORDER BY unvan
        """,
        (isletme,),
    )
    saticilar = cur.fetchall()
    cur.execute(
        "SELECT adres_id, COALESCE(baslik, adres_tipi) || ' — ' || acik_adres FROM Adresler WHERE isletme_id = %s ORDER BY adres_id",
        (isletme,),
    )
    adresler = cur.fetchall()
    # Satıcıların tanımladığı aktif ürünlerin varyantları; satıcı seçimiyle eşleşmeyen varyant kaydetmede reddedilir
    cur.execute(
        """
        SELECT v.varyant_id, v.sku || ' — ' || u.ad || ' ' || v.varyant_adi || ' (' || i.unvan || ')'
          FROM Urun_Varyantlari v
          JOIN Urunler u ON u.urun_id = v.urun_id
          JOIN Isletmeler i ON i.isletme_id = u.tanimlayan_isletme_id
         WHERE v.aktif_mi AND u.aktif_mi AND u.tanimlayan_isletme_id <> %s
         ORDER BY v.sku
        """,
        (isletme,),
    )
    varyantlar = cur.fetchall()
    cur.execute("SELECT birim_id, kod FROM Birimler ORDER BY birim_id")
    birimler = cur.fetchall()
    return saticilar, adresler, varyantlar, birimler


def _kalemleri_oku():
    """Formdaki dolu kalem satırları: [(varyant_id, birim_id, miktar), ...]. Hatalı satırda ValueError."""
    kalemler = []
    for i in range(KALEM_SAYISI):
        varyant = request.form.get(f"varyant_{i}", "").strip()
        miktar = request.form.get(f"miktar_{i}", "").strip().replace(",", ".")
        birim = request.form.get(f"birim_{i}", "").strip()
        if not varyant and not miktar:
            continue
        if not (varyant and miktar and birim):
            raise FormHatasi(f"{i + 1}. kalemde ürün, birim ve miktar birlikte girilmeli.")
        try:
            kalemler.append((int(varyant), int(birim), Decimal(miktar)))
        except (ValueError, InvalidOperation):
            raise FormHatasi(f"{i + 1}. kalemin miktarı sayı olmalı.") from None
    if not kalemler:
        raise FormHatasi("En az bir kalem girilmeli.")
    return kalemler


@siparis_bp.route("/yeni", methods=["GET", "POST"])
@giris_gerekli
def yeni():
    baglanti = istek_baglantisi()
    with baglanti.cursor() as cur:
        saticilar, adresler, varyantlar, birimler = _form_secenekleri(cur)
    secenekler = dict(saticilar=saticilar, adresler=adresler, varyantlar=varyantlar,
                      birimler=birimler, kalem_sayisi=KALEM_SAYISI)
    if request.method == "GET":
        return render_template("siparis_yeni.html", form={}, **secenekler)

    try:
        kalemler = _kalemleri_oku()
        satici_id = int(request.form["satici_id"])
        teslimat_adres_id = int(request.form["teslimat_adres_id"])
        fatura_adres_id = int(request.form["fatura_adres_id"])
    except FormHatasi as hata:
        flash(str(hata))
        return render_template("siparis_yeni.html", form=request.form, **secenekler), 400
    except (KeyError, ValueError):
        flash("Satıcı ve adres seçilmeli.")
        return render_template("siparis_yeni.html", form=request.form, **secenekler), 400

    alici_id = session["isletme_id"]
    try:
        # Başlık ve kalemler tek transaction'da: biri reddedilirse hiçbiri kaydedilmez
        with baglanti.cursor() as cur:
            # Kalemler satıcının ürünü olmalı ve hepsi aynı para biriminde fiyatlanmalı
            cur.execute(
                """
                SELECT array_agg(DISTINCT v.para_birimi_id), bool_and(u.tanimlayan_isletme_id = %s)
                  FROM Urun_Varyantlari v JOIN Urunler u ON u.urun_id = v.urun_id
                 WHERE v.varyant_id = ANY(%s)
                """,
                (satici_id, [k[0] for k in kalemler]),
            )
            para_birimleri, hepsi_saticinin = cur.fetchone()
            if not hepsi_saticinin:
                raise FormHatasi("Kalemlerdeki ürünlerin hepsi seçilen satıcıya ait olmalı.")
            if len(para_birimleri) != 1:
                raise FormHatasi("Bir siparişteki ürünlerin hepsi aynı para biriminde olmalı.")
            para_birimi_id = para_birimleri[0]

            cur.execute(
                """
                SELECT CASE WHEN p.kod_iso = 'TRY' THEN 1
                            ELSE (SELECT k.satis FROM Doviz_Kurlari k
                                   WHERE k.para_birimi_id = p.para_birimi_id AND k.kur_tarihi <= CURRENT_DATE
                                   ORDER BY k.kur_tarihi DESC LIMIT 1) END
                  FROM Para_Birimleri p WHERE p.para_birimi_id = %s
                """,
                (para_birimi_id,),
            )
            kur = cur.fetchone()[0]
            if kur is None:
                raise FormHatasi("Bu para birimi için tanımlı döviz kuru yok.")

            # Sipariş numarası kimlikten üretilir: SIP-2027-000123
            cur.execute(
                """
                SELECT nextval(pg_get_serial_sequence('siparisler', 'siparis_id')),
                       (SELECT durum_id FROM Siparis_Durumlari WHERE kod = 'TASLAK')
                """
            )
            siparis_id, taslak_id = cur.fetchone()
            cur.execute(
                """
                INSERT INTO Siparisler (siparis_id, siparis_no, alici_isletme_id, satici_isletme_id,
                                        teslimat_adres_id, fatura_adres_id, durum_id, para_birimi_id,
                                        kur_degeri, olusturan_id)
                VALUES (%s, 'SIP-' || to_char(CURRENT_DATE, 'YYYY') || '-' || lpad(%s::TEXT, 6, '0'),
                        %s, %s, %s, %s, %s, %s, %s, %s)
                """,
                (siparis_id, siparis_id, alici_id, satici_id, teslimat_adres_id, fatura_adres_id,
                 taslak_id, para_birimi_id, kur, session["kullanici_id"]),
            )
            for varyant_id, birim_id, miktar in kalemler:
                # Fiyat: müşteriye özel fiyat ya da liste fiyatı; KDV: bugünkü oran (ikisi de sipariş anında sabitlenir)
                cur.execute(
                    """
                    INSERT INTO Siparis_Detaylari (siparis_id, varyant_id, birim_id, miktar, birim_fiyat, kdv_orani)
                    SELECT %(siparis)s, v.varyant_id, %(birim)s, %(miktar)s,
                           fn_efektif_birim_fiyat(%(satici)s, %(alici)s, v.varyant_id, %(birim)s, %(miktar)s),
                           fn_gecerli_vergi_orani(u.kdv_vergi_id)
                      FROM Urun_Varyantlari v JOIN Urunler u ON u.urun_id = v.urun_id
                     WHERE v.varyant_id = %(varyant)s
                    """,
                    {"siparis": siparis_id, "birim": birim_id, "miktar": miktar, "satici": satici_id,
                     "alici": alici_id, "varyant": varyant_id},
                )
        baglanti.commit()
    except FormHatasi as hata:
        baglanti.rollback()
        flash(str(hata))
        return render_template("siparis_yeni.html", form=request.form, **secenekler), 400
    except psycopg2.Error as hata:
        baglanti.rollback()
        flash(veritabani_mesaji(hata))
        return render_template("siparis_yeni.html", form=request.form, **secenekler), 400

    flash("Sipariş taslak olarak kaydedildi.")
    return redirect(url_for("siparis.detay", siparis_id=siparis_id))


@siparis_bp.route("/<int:siparis_id>")
@giris_gerekli
def detay(siparis_id):
    with istek_baglantisi().cursor() as cur:
        cur.execute(
            """
            SELECT s.siparis_no, s.siparis_tarihi, a.unvan, sa.unvan, d.ad, s.genel_toplam, p.kod_iso, s.kur_degeri
              FROM Siparisler s
              JOIN Isletmeler a ON a.isletme_id = s.alici_isletme_id
              JOIN Isletmeler sa ON sa.isletme_id = s.satici_isletme_id
              JOIN Siparis_Durumlari d ON d.durum_id = s.durum_id
              JOIN Para_Birimleri p ON p.para_birimi_id = s.para_birimi_id
             WHERE s.siparis_id = %s AND %s IN (s.alici_isletme_id, s.satici_isletme_id)
            """,
            (siparis_id, session["isletme_id"]),
        )
        siparis = cur.fetchone()
        if siparis is None:
            abort(404)  # başka işletmenin siparişi de "bulunamadı" görünür
        cur.execute(
            """
            SELECT v.sku, v.varyant_adi, b.kod, sd.miktar, sd.birim_fiyat, sd.iskonto_orani, sd.kdv_orani,
                   ss.siparis_miktari, ss.sevk_edilen_miktar, ss.kalan_miktar, tb.kod
              FROM Siparis_Detaylari sd
              JOIN Urun_Varyantlari v ON v.varyant_id = sd.varyant_id
              JOIN Birimler b ON b.birim_id = sd.birim_id
              JOIN vw_siparis_sevk_durumu ss ON ss.siparis_detay_id = sd.siparis_detay_id
              JOIN Birimler tb ON tb.birim_id = ss.temel_birim_id
             WHERE sd.siparis_id = %s
             ORDER BY sd.siparis_detay_id
            """,
            (siparis_id,),
        )
        kalemler = cur.fetchall()
    return render_template("siparis_detay.html", siparis=siparis, kalemler=kalemler)
