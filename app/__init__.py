import os
import secrets

import psycopg2
from flask import Flask, render_template

from app.db import baglantiyi_kapat
from app.routes.giris import giris_bp
from app.routes.siparis import siparis_bp
from app.routes.stok import stok_bp
from app.routes.urunler import urunler_bp


def create_app():
    app = Flask(__name__)
    # SECRET_KEY oturum çerezini imzalar. .env'de yoksa rastgele üretilir; uygulama yeniden başlayınca oturumlar düşer.
    app.config["SECRET_KEY"] = os.getenv("SECRET_KEY") or secrets.token_hex(32)
    app.config["SESSION_COOKIE_HTTPONLY"] = True
    app.config["SESSION_COOKIE_SAMESITE"] = "Lax"

    app.register_blueprint(giris_bp)
    app.register_blueprint(siparis_bp)
    app.register_blueprint(stok_bp)
    app.register_blueprint(urunler_bp)
    app.teardown_appcontext(baglantiyi_kapat)

    # Türkçe Windows'ta bağlantı hatası UnicodeDecodeError olarak da gelebilir (README 1.6)
    @app.errorhandler(UnicodeDecodeError)
    @app.errorhandler(psycopg2.OperationalError)
    def veritabani_hatasi(hata):
        app.logger.error("Veritabanı hatası: %s", hata)
        return render_template("hata.html", mesaj="Veritabanına ulaşılamıyor. Lütfen daha sonra tekrar deneyin."), 503

    @app.errorhandler(404)
    def bulunamadi(hata):
        return render_template("hata.html", mesaj="Aradığınız sayfa ya da kayıt bulunamadı."), 404

    # Beklenmeyen hata: ayrıntı kullanıcıya değil günlüğe yazılır
    @app.errorhandler(500)
    def sunucu_hatasi(hata):
        return render_template("hata.html", mesaj="Beklenmeyen bir hata oluştu. Lütfen daha sonra tekrar deneyin."), 500

    return app
