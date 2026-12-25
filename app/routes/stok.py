"""Stok giriş/çıkış ekranı.

Uygulama rolünün stok defterine doğrudan yazma yetkisi yoktur (db/05_yetkiler); hareket
sp_stok_hareketi_yaz prosedürüyle, kaynak belgesi (SPOT sayım satırı) ile birlikte yazılır.
Prosedür, işlemi yapan kullanıcıyı her istekte ayarlanan app.kullanici_id değişkeninden okur ve
lokasyonun kullanıcının işletmesine ait olduğunu kendisi de kontrol eder.
"""
from decimal import Decimal, InvalidOperation

import psycopg2
from flask import Blueprint, flash, redirect, render_template, request, session, url_for

from app.db import istek_baglantisi
from app.ortak import giris_gerekli, veritabani_mesaji

stok_bp = Blueprint("stok", __name__, url_prefix="/stok")


def _secenekler(cur):
    isletme = session["isletme_id"]
    cur.execute(
        """
        SELECT l.lokasyon_id, d.kod || ' / ' || l.barkod
          FROM Depo_Lokasyonlari l
          JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
          JOIN Depolar d ON d.depo_id = b.depo_id
          JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
         WHERE s.isletme_id = %s AND l.aktif_mi
         ORDER BY d.kod, l.barkod
        """,
        (isletme,),
    )
    lokasyonlar = cur.fetchall()
    cur.execute(
        """
        SELECT v.varyant_id, v.sku || ' — ' || u.ad || ' ' || v.varyant_adi
          FROM Urun_Varyantlari v JOIN Urunler u ON u.urun_id = v.urun_id
         WHERE v.aktif_mi
         ORDER BY v.sku
        """
    )
    varyantlar = cur.fetchall()
    cur.execute(
        """
        SELECT pl.lot_id, v.sku || ' / ' || pl.lot_no
          FROM Parti_Lotlar pl JOIN Urun_Varyantlari v ON v.varyant_id = pl.varyant_id
         ORDER BY v.sku, pl.lot_no
        """
    )
    lotlar = cur.fetchall()
    # Kendi depolarındaki son hareketler
    cur.execute(
        """
        SELECT h.islem_tarihi, t.kod, t.yon, v.sku, l.barkod, pl.lot_no, h.miktar,
               COALESCE(say.sayim_no, 'irsaliye/transfer')
          FROM Stok_Hareketleri h
          JOIN Hareket_Tipleri t ON t.hareket_tipi_id = h.hareket_tipi_id
          JOIN Urun_Varyantlari v ON v.varyant_id = h.varyant_id
          JOIN Depo_Lokasyonlari l ON l.lokasyon_id = h.lokasyon_id
          JOIN Depo_Bolgeleri b ON b.bolge_id = l.bolge_id
          JOIN Depolar d ON d.depo_id = b.depo_id
          JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
          LEFT JOIN Parti_Lotlar pl ON pl.lot_id = h.lot_id
          LEFT JOIN Stok_Sayim_Detaylari sd ON sd.sayim_detay_id = h.sayim_detay_id
          LEFT JOIN Stok_Sayimlari say ON say.sayim_id = sd.sayim_id
         WHERE s.isletme_id = %s
         ORDER BY h.hareket_id DESC
         LIMIT 20
        """,
        (isletme,),
    )
    hareketler = cur.fetchall()
    return dict(lokasyonlar=lokasyonlar, varyantlar=varyantlar, lotlar=lotlar, hareketler=hareketler)


@stok_bp.route("/hareket", methods=["GET", "POST"])
@giris_gerekli
def hareket():
    baglanti = istek_baglantisi()
    if request.method == "POST":
        try:
            lokasyon_id = int(request.form["lokasyon_id"])
            varyant_id = int(request.form["varyant_id"])
            lot_id = int(request.form["lot_id"]) if request.form.get("lot_id") else None
            yon = request.form["yon"]
            miktar = Decimal(request.form["miktar"].replace(",", "."))
            maliyet = request.form.get("birim_maliyet", "").strip().replace(",", ".")
            maliyet = Decimal(maliyet) if maliyet else None
        except (KeyError, ValueError, InvalidOperation):
            flash("Formdaki alanları kontrol edin.")
        else:
            try:
                with baglanti.cursor() as cur:
                    cur.execute(
                        "CALL sp_stok_hareketi_yaz(%s, %s, %s, %s, %s, %s, NULL)",
                        (lokasyon_id, varyant_id, lot_id, yon, miktar, maliyet),
                    )
                    hareket_id = cur.fetchone()[0]
                baglanti.commit()
                flash(f"Stok hareketi kaydedildi (hareket no {hareket_id}).")
                return redirect(url_for("stok.hareket"))
            except psycopg2.Error as hata:
                baglanti.rollback()
                flash(veritabani_mesaji(hata))
    with baglanti.cursor() as cur:
        secenekler = _secenekler(cur)
    return render_template("stok_hareket.html", form=request.form, **secenekler), (400 if request.method == "POST" else 200)


@stok_bp.route("/bakiye")
@giris_gerekli
def bakiye():
    """Giriş yapmış işletmenin depo ve varyant bazlı stok bakiyelerini vw_depo_stok üzerinden listeler."""
    isletme = session["isletme_id"]
    depo_param = request.args.get("depo_id", "").strip()
    secili_depo = None
    if depo_param:
        try:
            secili_depo = int(depo_param)
        except ValueError:
            flash("Geçersiz depo seçimi.")

    baglanti = istek_baglantisi()
    with baglanti.cursor() as cur:
        cur.execute(
            """
            SELECT d.depo_id, d.kod || ' — ' || d.ad
              FROM Depolar d
              JOIN Isletme_Subeleri s ON s.sube_id = d.sube_id
             WHERE s.isletme_id = %s
             ORDER BY d.kod
            """,
            (isletme,),
        )
        depolar = cur.fetchall()

        if secili_depo is not None:
            cur.execute(
                """
                SELECT depo_kodu, depo_adi, sku, urun_adi, varyant_adi, birim_kodu,
                       fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar
                  FROM vw_depo_stok
                 WHERE isletme_id = %s AND depo_id = %s
                 ORDER BY depo_kodu, sku
                """,
                (isletme, secili_depo),
            )
        else:
            cur.execute(
                """
                SELECT depo_kodu, depo_adi, sku, urun_adi, varyant_adi, birim_kodu,
                       fiziksel_miktar, rezerve_miktar, kullanilabilir_miktar
                  FROM vw_depo_stok
                 WHERE isletme_id = %s
                 ORDER BY depo_kodu, sku
                """,
                (isletme,),
            )
        bakiyeler = cur.fetchall()

    return render_template(
        "stok_bakiye.html",
        depolar=depolar,
        secili_depo=secili_depo,
        bakiyeler=bakiyeler,
    )
