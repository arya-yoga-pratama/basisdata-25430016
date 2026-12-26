USE perpus_016;

-- =============================================================
-- SKENARIO 1: PEMINJAMAN 2 BUKU -> COMMIT
-- =============================================================
START TRANSACTION;

-- Kunci baris eksemplar agar tidak dipinjam dua transaksi sekaligus
SELECT id_eksemplar, status_eksemplar FROM eksemplar
WHERE id_eksemplar IN ('E037', 'E038') FOR UPDATE;

-- Trigger memeriksa anggota aktif (AB-02)
INSERT INTO peminjaman (id_peminjaman, nomor_anggota, id_petugas,
                        tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ('PJM-20261105-001', 'A002', 'PT001', '2026-11-05', '2026-11-12');

-- Trigger memeriksa ketersediaan (AB-03) dan batas 10 (AB-04)
INSERT INTO detail_peminjaman (id_peminjaman, id_eksemplar)
VALUES ('PJM-20261105-001', 'E037'),
       ('PJM-20261105-001', 'E038');
SET @baris := ROW_COUNT();

SELECT COUNT(*) INTO @petugas FROM petugas
WHERE id_petugas = 'PT001' AND status_petugas = 'Aktif';
SELECT COUNT(*) INTO @jumlah FROM detail_peminjaman
WHERE id_peminjaman = 'PJM-20261105-001';

SELECT @baris AS row_count_detail, @jumlah AS jumlah_eksemplar,
       @petugas AS petugas_aktif,
       IF(@baris = 2 AND @jumlah BETWEEN 1 AND 10 AND @petugas = 1,
          'COMMIT', 'ROLLBACK') AS keputusan;

COMMIT;

SELECT d.id_peminjaman, d.id_eksemplar, d.status_detail, e.status_eksemplar
FROM detail_peminjaman d JOIN eksemplar e ON e.id_eksemplar = d.id_eksemplar
WHERE d.id_peminjaman = 'PJM-20261105-001';

-- =============================================================
-- SKENARIO 2: TRANSAKSI TANPA EKSEMPLAR -> ROLLBACK
-- E001 dan E002 sedang dipinjam
-- =============================================================
START TRANSACTION;

INSERT INTO peminjaman (id_peminjaman, nomor_anggota, id_petugas,
                        tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ('PJM-20261105-002', 'A006', 'PT001', '2026-11-05', '2026-11-12');

INSERT INTO detail_peminjaman (id_peminjaman, id_eksemplar)
SELECT 'PJM-20261105-002', id_eksemplar FROM eksemplar
WHERE id_eksemplar IN ('E001', 'E002') AND status_eksemplar = 'Tersedia';
SET @baris := ROW_COUNT();

SELECT @baris AS row_count_detail,
       IF(@baris = 0, 'ROLLBACK', 'PERIKSA LAGI') AS keputusan;

ROLLBACK;

SELECT COUNT(*) AS jumlah_header FROM peminjaman
WHERE id_peminjaman = 'PJM-20261105-002';

-- =============================================================
-- SKENARIO 3: EKSEMPLAR KE-11 (melebihi P + 2) -> ROLLBACK
-- Baris INSERT terakhir HARUS error AB-04
-- =============================================================
START TRANSACTION;

INSERT INTO peminjaman (id_peminjaman, nomor_anggota, id_petugas,
                        tanggal_pinjam, tanggal_jatuh_tempo)
VALUES ('PJM-20261105-003', 'A008', 'PT001', '2026-11-05', '2026-11-12');

-- Eksemplar ditulis langsung: INSERT ... SELECT dari tabel eksemplar
-- ditolak (ERROR 1442) karena trigger mengubah tabel tersebut
INSERT INTO detail_peminjaman (id_peminjaman, id_eksemplar)
VALUES ('PJM-20261105-003', 'E003'), ('PJM-20261105-003', 'E006'),
       ('PJM-20261105-003', 'E013'), ('PJM-20261105-003', 'E018'),
       ('PJM-20261105-003', 'E021'), ('PJM-20261105-003', 'E023'),
       ('PJM-20261105-003', 'E025'), ('PJM-20261105-003', 'E028'),
       ('PJM-20261105-003', 'E032'), ('PJM-20261105-003', 'E034');

SELECT ROW_COUNT() AS row_count_detail;   -- 10

INSERT INTO detail_peminjaman (id_peminjaman, id_eksemplar)
VALUES ('PJM-20261105-003', 'E039');      -- ditolak: AB-04

ROLLBACK;

-- Bukti: jalankan terpisah, hasilnya 0
SELECT COUNT(*) AS jumlah_header FROM peminjaman
WHERE id_peminjaman = 'PJM-20261105-003';

-- =============================================================
-- SKENARIO 4: PENGEMBALIAN TERLAMBAT + DENDA -> COMMIT
-- Melanjutkan skenario 1, terlambat 2 hari, denda 8000 per hari
-- =============================================================
START TRANSACTION;

SELECT id_eksemplar, status_detail FROM detail_peminjaman
WHERE id_peminjaman = 'PJM-20261105-001' FOR UPDATE;

-- Trigger mengubah status detail, eksemplar, dan peminjaman
INSERT INTO pengembalian (id_pengembalian, id_peminjaman, id_eksemplar,
                          id_petugas, tanggal_pengembalian)
VALUES ('RET-20261114-001', 'PJM-20261105-001', 'E037', 'PT001', '2026-11-14'),
       ('RET-20261114-002', 'PJM-20261105-001', 'E038', 'PT001', '2026-11-14');
SET @kembali := ROW_COUNT();

-- Trigger memeriksa hari_terlambat (AB-07)
INSERT INTO denda (id_denda, id_pengembalian, hari_terlambat, nominal_denda)
SELECT IF(pg.id_eksemplar = 'E037', 'D018', 'D019'), pg.id_pengembalian,
       DATEDIFF(pg.tanggal_pengembalian, p.tanggal_jatuh_tempo),
       DATEDIFF(pg.tanggal_pengembalian, p.tanggal_jatuh_tempo) * 8000
FROM pengembalian pg
JOIN peminjaman p ON p.id_peminjaman = pg.id_peminjaman
WHERE pg.id_peminjaman = 'PJM-20261105-001'
  AND pg.tanggal_pengembalian > p.tanggal_jatuh_tempo;
SET @denda := ROW_COUNT();

SELECT status_peminjaman INTO @status FROM peminjaman
WHERE id_peminjaman = 'PJM-20261105-001';

SELECT @kembali AS baris_kembali, @denda AS baris_denda, @status AS status_pinjam,
       IF(@kembali = 2 AND @denda = 2 AND @status = 'Selesai',
          'COMMIT', 'ROLLBACK') AS keputusan;

COMMIT;

SELECT * FROM denda WHERE id_denda IN ('D018', 'D019');
