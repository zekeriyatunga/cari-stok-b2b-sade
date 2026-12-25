"""Bütün ekranların ortak yardımcıları: giriş zorunluluğu ve veritabanı hatasının kullanıcıya gösterilmesi."""
from functools import wraps

from flask import redirect, session, url_for


def giris_gerekli(gorunum):
    """Giriş yapılmamışsa giriş sayfasına yönlendirir. Korunacak her sayfaya eklenir."""
    @wraps(gorunum)
    def sarmalayici(*args, **kwargs):
        if "kullanici_id" not in session:
            return redirect(url_for("giris.giris"))
        return gorunum(*args, **kwargs)
    return sarmalayici


def veritabani_mesaji(hata):
    """PostgreSQL hatasının kullanıcıya gösterilecek ilk satırı (kısıt ya da tetikleyici mesajı)."""
    diag = getattr(hata, "diag", None)
    if diag is not None and diag.message_primary:
        return diag.message_primary
    return "İşlem veritabanı tarafından reddedildi."
