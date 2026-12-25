CREATE USER IF NOT EXISTS 'mhs_016'@'localhost' IDENTIFIED BY '<password_mhs>';
GRANT ALL PRIVILEGES ON perpus_016.* TO 'mhs_016'@'localhost';

-- ---------- BAGIAN 2: jalankan SESUDAH file view ----------
-- Role petugas
CREATE ROLE IF NOT EXISTS r_petugas_016;
GRANT SELECT ON perpus_016.v_petugas_anggota        TO r_petugas_016;
GRANT SELECT ON perpus_016.v_petugas_pinjaman_aktif TO r_petugas_016;
GRANT SELECT, UPDATE ON perpus_016.v_petugas_eksemplar_tersedia TO r_petugas_016;

-- Role kepala perpustakaan
CREATE ROLE IF NOT EXISTS r_kepala_016;
GRANT SELECT ON perpus_016.v_kepala_rekap_peminjaman TO r_kepala_016;
GRANT SELECT ON perpus_016.v_kepala_rekap_denda      TO r_kepala_016;

-- Role anggota
CREATE ROLE IF NOT EXISTS r_anggota_016;
GRANT SELECT ON perpus_016.v_anggota_katalog TO r_anggota_016;

-- Akun petugas
CREATE USER IF NOT EXISTS 'petugas_016'@'localhost' IDENTIFIED BY '<password_petugas>';
GRANT r_petugas_016 TO 'petugas_016'@'localhost';
SET DEFAULT ROLE r_petugas_016 TO 'petugas_016'@'localhost';

-- Akun kepala
CREATE USER IF NOT EXISTS 'kepala_016'@'localhost' IDENTIFIED BY '<password_kepala>';
GRANT r_kepala_016 TO 'kepala_016'@'localhost';
SET DEFAULT ROLE r_kepala_016 TO 'kepala_016'@'localhost';

-- Akun anggota
CREATE USER IF NOT EXISTS 'anggota_016'@'localhost' IDENTIFIED BY '<password_anggota>';
GRANT r_anggota_016 TO 'anggota_016'@'localhost';
SET DEFAULT ROLE r_anggota_016 TO 'anggota_016'@'localhost';

-- Pemeriksaan
SHOW GRANTS FOR r_petugas_016;
SHOW GRANTS FOR r_kepala_016;
SHOW GRANTS FOR r_anggota_016;
