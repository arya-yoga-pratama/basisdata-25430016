USE kopma_016;

-- ---------- D.2 Role dan akun kasir ----------
CREATE ROLE IF NOT EXISTS r_kasir_016;
GRANT SELECT ON kopma_016.v_kasir_anggota TO r_kasir_016;
GRANT SELECT ON kopma_016.v_kasir_barang  TO r_kasir_016;

CREATE USER IF NOT EXISTS 'kasir_016'@'localhost' IDENTIFIED BY '<password_kasir>';
GRANT r_kasir_016 TO 'kasir_016'@'localhost';
SET DEFAULT ROLE r_kasir_016 TO 'kasir_016'@'localhost';

-- ---------- E.1 Role dan akun ketua ----------
CREATE ROLE IF NOT EXISTS r_ketua_016;
GRANT SELECT ON kopma_016.v_omzet_harian   TO r_ketua_016;
GRANT SELECT ON kopma_016.v_barang_menipis TO r_ketua_016;

CREATE USER IF NOT EXISTS 'ketua_016'@'localhost' IDENTIFIED BY '<password_ketua>';
GRANT r_ketua_016 TO 'ketua_016'@'localhost';
SET DEFAULT ROLE r_ketua_016 TO 'ketua_016'@'localhost';

SHOW GRANTS FOR r_kasir_016;
SHOW GRANTS FOR r_ketua_016;

-- ---------- E.2 Kasir berhenti bekerja (jalankan TERAKHIR) ----------
REVOKE r_kasir_016 FROM 'kasir_016'@'localhost';
ALTER USER 'kasir_016'@'localhost' ACCOUNT LOCK;
SHOW GRANTS FOR 'kasir_016'@'localhost';
