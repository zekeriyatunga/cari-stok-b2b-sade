-- Örnek verileri doğru sırayla yükler (modül numarası = bağımlılık sırası).
-- Çalıştırma: repo kökünden, db/kur.sql'den sonra  psql -U postgres -d cari_stok -f db/ornek_veri_yukle.sql
-- Dosyalar tek tek de çalıştırılabilir; o zaman sıra aşağıdaki gibi olmalı ve -v ON_ERROR_STOP=1 verilmeli.

\encoding UTF8
\set ON_ERROR_STOP on

\i db/02_ornek_veri/M01_referans_veri.sql
\i db/02_ornek_veri/M02_isletme_veri.sql
\i db/02_ornek_veri/M03_rbac_veri.sql
\i db/02_ornek_veri/M04_katalog_veri.sql
\i db/02_ornek_veri/M05_fiyat_veri.sql
\i db/02_ornek_veri/M06_depo_veri.sql
\i db/02_ornek_veri/M07_teklif_veri.sql
\i db/02_ornek_veri/M08_siparis_veri.sql
\i db/02_ornek_veri/M09_lojistik_veri.sql
\i db/02_ornek_veri/M11_depo_islem_veri.sql
\i db/02_ornek_veri/M12_fatura_veri.sql
\i db/02_ornek_veri/M13_finans_veri.sql
\i db/02_ornek_veri/M14_denetim_veri.sql
