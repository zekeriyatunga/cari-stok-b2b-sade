from decimal import Decimal, InvalidOperation

import psycopg2
from flask import Blueprint, flash, redirect, render_template, request, session, url_for

from app.db import istek_baglantisi
from app.ortak import giris_gerekli, veritabani_mesaji

urunler_bp = Blueprint("urunler", __name__, url_prefix="/urunler")

VARYANT_SAYISI = 3
URUN_TIPLERI = [("TICARI", "Ticari mal"), ("HAMMADDE", "Hammadde"), ("YARI_MAMUL", "Yarı mamul"),
                ("MAMUL", "Mamul"), ("SET", "Set")]

KISIT_MESAJLARI = {
    "uq_urunler_isletme_kod": "Bu ürün kodu işletmenizde zaten kayıtlı.",
    "urun_varyantlari_sku_key": "Bu SKU başka bir üründe kullanılıyor, farklı bir SKU girin.",
    "urun_varyantlari_gtin_key": "Bu barkod (GTIN) başka bir üründe kullanılıyor.",
    "uq_urun_varyantlari_urun_ad": "Aynı ürünün iki varyantı aynı adı taşıyamaz.",
}


class FormHatasi(ValueError):
    pass


@urunler_bp.route("/")
@giris_gerekli
def liste():
    with istek_baglantisi().cursor() as cur:
        cur.execute(
            """
            SELECT u.urun_kodu, u.ad, k.ad, m.ad, b.kod, fn_gecerli_vergi_orani(u.kdv_vergi_id),
                   v.sku, v.varyant_adi, v.liste_fiyati, p.kod_iso, u.aktif_mi AND COALESCE(v.aktif_mi, TRUE)
              FROM Urunler u
              JOIN Kategoriler k ON k.kategori_id = u.kategori_id
              JOIN Birimler b ON b.birim_id = u.temel_birim_id
              LEFT JOIN Markalar m ON m.marka_id = u.marka_id
              LEFT JOIN Urun_Varyantlari v ON v.urun_id = u.urun_id
              LEFT JOIN Para_Birimleri p ON p.para_birimi_id = v.para_birimi_id
             WHERE u.tanimlayan_isletme_id = %s
             ORDER BY u.urun_kodu, v.sku
            """,
            (session["isletme_id"],),
        )
        urunler = cur.fetchall()
    return render_template("urun_liste.html", urunler=urunler)


def _form_secenekleri(cur):
    cur.execute("SELECT kategori_id, ad FROM Kategoriler ORDER BY ad")
    kategoriler = cur.fetchall()
    cur.execute("SELECT marka_id, ad FROM Markalar ORDER BY ad")
    markalar = cur.fetchall()
    cur.execute("SELECT birim_id, ad FROM Birimler ORDER BY birim_id")
    birimler = cur.fetchall()
    cur.execute("SELECT vergi_id, ad FROM Vergi_Tanimlari WHERE vergi_tipi = 'KDV' ORDER BY vergi_id")
    kdvler = cur.fetchall()
    cur.execute("SELECT para_birimi_id, kod_iso FROM Para_Birimleri ORDER BY para_birimi_id")
    para_birimleri = cur.fetchall()
    return dict(kategoriler=kategoriler, markalar=markalar, birimler=birimler, kdvler=kdvler,
                para_birimleri=para_birimleri, urun_tipleri=URUN_TIPLERI, varyant_sayisi=VARYANT_SAYISI)


def _metin(ad):
    return request.form.get(ad, "").replace("\0", "").strip()


def _secim(ad, secenekler, etiket):
    secilen = _metin(ad)
    for kimlik, _ in secenekler:
        if str(kimlik) == secilen:
            return kimlik
    raise FormHatasi(f"{etiket} seçilmeli.")


def _urunu_oku(secenekler):
    urun = {
        "kod": _metin("urun_kodu"),
        "ad": _metin("ad"),
        "tip": _secim("urun_tipi", URUN_TIPLERI, "Ürün tipi"),
        "kategori": _secim("kategori_id", secenekler["kategoriler"], "Kategori"),
        "marka": _secim("marka_id", secenekler["markalar"], "Marka") if _metin("marka_id") else None,
        "birim": _secim("temel_birim_id", secenekler["birimler"], "Temel birim"),
        "kdv": _secim("kdv_vergi_id", secenekler["kdvler"], "KDV"),
    }
    if not urun["kod"] or not urun["ad"]:
        raise FormHatasi("Ürün kodu ve ürün adı girilmeli.")
    return urun


def _varyantlari_oku(secenekler):
    varyantlar = []
    for i in range(VARYANT_SAYISI):
        sku, ad, gtin, fiyat = (_metin(f"{alan}_{i}") for alan in ("sku", "varyant_adi", "gtin", "liste_fiyati"))
        if not (sku or ad or gtin or fiyat):
            continue
        if not (sku and ad and fiyat):
            raise FormHatasi(f"{i + 1}. varyantta SKU, varyant adı ve liste fiyatı birlikte girilmeli.")
        try:
            fiyat = Decimal(fiyat.replace(",", "."))
        except InvalidOperation:
            raise FormHatasi(f"{i + 1}. varyantın liste fiyatı sayı olmalı.") from None
        if not fiyat.is_finite() or fiyat < 0:
            raise FormHatasi(f"{i + 1}. varyantın liste fiyatı sıfır ya da pozitif bir sayı olmalı.")
        para_birimi = _secim(f"para_birimi_{i}", secenekler["para_birimleri"], f"{i + 1}. varyantın para birimi")
        varyantlar.append((para_birimi, sku, gtin or None, ad, fiyat))
    if not varyantlar:
        raise FormHatasi("En az bir varyant girilmeli.")
    return varyantlar


@urunler_bp.route("/yeni", methods=["GET", "POST"])
@giris_gerekli
def yeni():
    baglanti = istek_baglantisi()
    with baglanti.cursor() as cur:
        secenekler = _form_secenekleri(cur)
    if request.method == "GET":
        return render_template("urun_yeni.html", form={}, **secenekler)

    try:
        urun = _urunu_oku(secenekler)
        varyantlar = _varyantlari_oku(secenekler)
        with baglanti.cursor() as cur:
            cur.execute(
                """
                INSERT INTO Urunler (tanimlayan_isletme_id, kategori_id, marka_id, temel_birim_id, kdv_vergi_id,
                                     urun_kodu, ad, urun_tipi)
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
                RETURNING urun_id
                """,
                (session["isletme_id"], urun["kategori"], urun["marka"], urun["birim"], urun["kdv"],
                 urun["kod"], urun["ad"], urun["tip"]),
            )
            urun_id = cur.fetchone()[0]
            for varyant in varyantlar:
                cur.execute(
                    """
                    INSERT INTO Urun_Varyantlari (urun_id, para_birimi_id, sku, gtin, varyant_adi, liste_fiyati)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    """,
                    (urun_id, *varyant),
                )
        baglanti.commit()
    except FormHatasi as hata:
        baglanti.rollback()
        flash(str(hata))
        return render_template("urun_yeni.html", form=request.form, **secenekler), 400
    except psycopg2.Error as hata:
        baglanti.rollback()
        if isinstance(hata, psycopg2.DataError):
            flash("Girilen değerlerden biri izin verilenden uzun ya da büyük.")
        else:
            flash(KISIT_MESAJLARI.get(hata.diag.constraint_name) or veritabani_mesaji(hata))
        return render_template("urun_yeni.html", form=request.form, **secenekler), 400

    flash(f"{urun['kod']} kodlu ürün {len(varyantlar)} varyantla kaydedildi.")
    return redirect(url_for("urunler.liste"))
