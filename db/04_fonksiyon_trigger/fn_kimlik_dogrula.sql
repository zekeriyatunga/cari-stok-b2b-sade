-- Fonksiyon: fn_kimlik_dogrula(kullanici_adi, sifre)
-- Modül: M3 Kullanıcı ve yetki (RBAC) | Sahibi: Zekeriya
-- Tanım: docs/veri_sozlugu/00_nesneler.md dosyasında "fn_kimlik_dogrula"
-- Gereksinim: pgcrypto eklentisi (db/kur.sql kurar) ve 15, 18, 19 numaralı tablolar.
--
-- Giriş başarılıysa tek satır döner ve son_giris güncellenir.
-- Kullanıcı yoksa, pasifse ya da şifre yanlışsa hiç satır dönmez; hangisi olduğu bilerek söylenmez.
-- Dönen isletme_id değerini Flask her istekte app.isletme_id olarak ayarlar (RLS bunu kullanır).
--
-- Şifreler crypt(sifre, gen_salt('bf', 12)) ile saklanmalıdır ($2a$ ile başlar).
-- pgcrypto, Python bcrypt kütüphanesinin ürettiği $2b$ biçimini tanımaz.

CREATE OR REPLACE FUNCTION fn_kimlik_dogrula(p_kullanici_adi VARCHAR, p_sifre TEXT)
RETURNS TABLE (
    kullanici_id INT,
    isletme_id INT,
    ad VARCHAR,
    soyad VARCHAR,
    roller VARCHAR[]
)
LANGUAGE sql
-- Çağıran rolün sifre_hash sütununu okuma yetkisi olmasa da fonksiyon sahibinin yetkisiyle çalışır
SECURITY DEFINER
-- SECURITY DEFINER için şart: çağıran kişi araya sahte bir tablo ya da crypt() koyamasın
SET search_path = public, pg_temp
AS $$
    UPDATE Kullanicilar k
       SET son_giris = now()
     WHERE k.kullanici_adi = p_kullanici_adi
       AND k.aktif_mi
       -- crypt, kayıtlı hash'in içindeki tuzu kullanır; şifre doğruysa aynı hash çıkar
       AND k.sifre_hash = crypt(p_sifre, k.sifre_hash)
    RETURNING
        k.kullanici_id,
        k.isletme_id,
        k.ad,
        k.soyad,
        ARRAY(
            SELECT r.kod
              FROM Kullanici_Rolleri kr
              JOIN Roller r ON r.rol_id = kr.rol_id
             WHERE kr.kullanici_id = k.kullanici_id
             ORDER BY r.kod
        );
$$;

-- Fonksiyonlar varsayılan olarak herkese açıktır; burada kapatılır. Uygulama rolü cari_app'e EXECUTE yetkisini
-- db/05_yetkiler/yetkiler.sql verir.
REVOKE EXECUTE ON FUNCTION fn_kimlik_dogrula(VARCHAR, TEXT) FROM PUBLIC;
