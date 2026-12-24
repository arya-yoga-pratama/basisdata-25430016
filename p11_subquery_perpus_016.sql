USE perpus_016;

-- -------------------------------------------------------------
-- 1. SUBQUERY SKALAR
-- Denda mana yang nominalnya di atas rata-rata semua denda?
-- -------------------------------------------------------------
SELECT id_denda, id_pengembalian, hari_terlambat, nominal_denda, status_bayar
FROM denda
WHERE nominal_denda > (SELECT AVG(nominal_denda) FROM denda)
ORDER BY nominal_denda DESC, id_denda;

-- -------------------------------------------------------------
-- 2. SUBQUERY BERKORELASI (NOT EXISTS)
-- Anggota mana yang belum pernah meminjam buku?
-- -------------------------------------------------------------
SELECT a.nomor_anggota, a.nama_anggota, a.status_anggota
FROM anggota a
WHERE NOT EXISTS (SELECT 1
                  FROM peminjaman p
                  WHERE p.nomor_anggota = a.nomor_anggota)
ORDER BY a.nomor_anggota;

-- -------------------------------------------------------------
-- 3. TABEL TURUNAN
-- Rata-rata jumlah eksemplar per transaksi peminjaman.
-- Hanya transaksi yang punya detail yang dihitung.
-- -------------------------------------------------------------
SELECT COUNT(*)               AS jumlah_transaksi,
       SUM(t.jumlah)          AS total_eksemplar,
       ROUND(AVG(t.jumlah),2) AS rata_eksemplar
FROM (SELECT id_peminjaman, COUNT(*) AS jumlah
      FROM detail_peminjaman
      GROUP BY id_peminjaman) AS t;

-- -------------------------------------------------------------
-- 4. OPERASI HIMPUNAN: INTERSECT
-- Anggota yang pernah meminjam DAN pernah terkena denda.
-- -------------------------------------------------------------
SELECT nomor_anggota FROM peminjaman
INTERSECT
SELECT p.nomor_anggota
FROM denda d
JOIN pengembalian pg ON pg.id_pengembalian = d.id_pengembalian
JOIN peminjaman p    ON p.id_peminjaman = pg.id_peminjaman
ORDER BY nomor_anggota;

-- -------------------------------------------------------------
-- 5. OPERASI HIMPUNAN: EXCEPT
-- Anggota yang pernah meminjam tetapi TIDAK pernah terkena denda.
-- -------------------------------------------------------------
SELECT nomor_anggota FROM peminjaman
EXCEPT
SELECT p.nomor_anggota
FROM denda d
JOIN pengembalian pg ON pg.id_pengembalian = d.id_pengembalian
JOIN peminjaman p    ON p.id_peminjaman = pg.id_peminjaman
ORDER BY nomor_anggota;

-- -------------------------------------------------------------
-- 6. UJI JEBAKAN NOT IN
-- buku.isbn_buku boleh NULL.
-- Kebutuhan: apakah ISBN usulan 9786029999999 belum ada di katalog?
-- -------------------------------------------------------------

-- 6A. Kondisi awal (belum ada ISBN NULL): hasil 1 baris
SELECT '9786029999999' AS isbn_usulan FROM DUAL
WHERE '9786029999999' NOT IN (SELECT isbn_buku FROM buku);

-- 6B. Kasus uji: tambah 1 buku tanpa ISBN, lalu dibatalkan
START TRANSACTION;

INSERT INTO buku (id_buku, isbn_buku, judul_buku, penulis_buku,
                  penerbit_buku, tahun_terbit_buku, kategori_buku)
VALUES ('B013', NULL, 'Arsip Cerita Lampung', 'Tim Perpustakaan',
        'Perpustakaan', 2020, 'Sejarah');

-- Versi NOT IN (terjebak): 0 baris
SELECT '9786029999999' AS isbn_usulan FROM DUAL
WHERE '9786029999999' NOT IN (SELECT isbn_buku FROM buku);

-- Perbaikan 1, NOT IN dengan saringan NULL: 1 baris
SELECT '9786029999999' AS isbn_usulan FROM DUAL
WHERE '9786029999999' NOT IN (SELECT isbn_buku FROM buku
                              WHERE isbn_buku IS NOT NULL);

-- Perbaikan 2, NOT EXISTS: 1 baris
SELECT '9786029999999' AS isbn_usulan FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM buku b
                  WHERE b.isbn_buku = '9786029999999');

ROLLBACK;

-- Bukti data uji sudah hilang: hasil 0
SELECT COUNT(*) AS sisa_data_uji FROM buku WHERE id_buku = 'B013';

-- -------------------------------------------------------------
-- 7. PEMBANDING: versi JOIN dari kueri nomor 2
-- -------------------------------------------------------------
SELECT a.nomor_anggota, a.nama_anggota, a.status_anggota
FROM anggota a
LEFT JOIN peminjaman p ON p.nomor_anggota = a.nomor_anggota
WHERE p.id_peminjaman IS NULL
ORDER BY a.nomor_anggota;
