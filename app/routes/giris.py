from flask import Blueprint, flash, redirect, render_template, request, session, url_for

from app.db import istek_baglantisi
from app.ortak import giris_gerekli  # noqa: F401  (eski içe aktarmalar bozulmasın diye burada da duruyor)

giris_bp = Blueprint("giris", __name__)


@giris_bp.route("/giris", methods=["GET", "POST"])
def giris():
    if request.method == "GET":
        if "kullanici_id" in session:
            return redirect(url_for("giris.anasayfa"))
        return render_template("giris.html")

    kullanici_adi = request.form.get("kullanici_adi", "").strip()
    sifre = request.form.get("sifre", "")
    # PostgreSQL metinleri NUL karakteri içeremez; temizlenmezse sorgu 500 hatası verir
    kullanici_adi, sifre = kullanici_adi.replace("\0", ""), sifre.replace("\0", "")

    # Önceki oturumdan bir şey kalmasın
    session.clear()

    baglanti = istek_baglantisi()
    with baglanti.cursor() as cur:
        cur.execute(
            "SELECT kullanici_id, isletme_id, ad, soyad, roller FROM fn_kimlik_dogrula(%s, %s)",
            (kullanici_adi, sifre),
        )
        kullanici = cur.fetchone()
    baglanti.commit()  # fonksiyon son_giris alanını günceller

    if kullanici is None:
        flash("Kullanıcı adı veya şifre hatalı.")
        return render_template("giris.html", kullanici_adi=kullanici_adi), 401

    session["kullanici_id"], session["isletme_id"], ad, soyad, session["roller"] = kullanici
    session["ad_soyad"] = f"{ad} {soyad}"
    return redirect(url_for("giris.anasayfa"))


@giris_bp.route("/cikis", methods=["POST"])
def cikis():
    session.clear()
    return redirect(url_for("giris.giris"))


@giris_bp.route("/")
@giris_gerekli
def anasayfa():
    with istek_baglantisi().cursor() as cur:
        cur.execute("SELECT unvan FROM Isletmeler WHERE isletme_id = %s", (session["isletme_id"],))
        isletme = cur.fetchone()
    return render_template("anasayfa.html", isletme=isletme[0] if isletme else "")
