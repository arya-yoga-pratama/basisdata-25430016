USE perpus_016;

-- Mode ketat wajib untuk sesi ini.
SET SESSION sql_mode = CONCAT(@@sql_mode, ',ONLY_FULL_GROUP_BY');

-- Pemeriksaan data (bukan laporan): jumlah baris tabel transaksi.
-- Hasil diharapkan: peminjaman 80 | detail 95 | pengembalian 69 | denda 17
SELECT (SELECT COUNT(*) FROM peminjaman)        AS peminjaman,
       (SELECT COUNT(*) FROM detail_peminjaman) AS detail,
       (SELECT COUNT(*) FROM pengembalian)      AS pengembalian,
       (SELECT COUNT(*) FROM denda)             AS denda;


-- ---------------------------------------------------------------------
-- KI-01  Aktivitas peminjaman harian            [WITH ROLLUP]
-- Pertanyaan : Berapa transaksi peminjaman dan berapa eksemplar yang
--              dipinjam pada setiap tanggal, dan berapa totalnya?
-- Kelompok   : 8 tanggal pinjam (2026-10-05 s.d. 2026-10-26) + 1 baris total
-- Catatan    : Ada 22 peminjaman yang belum punya baris detail, jadi dipakai
--              LEFT JOIN agar transaksinya tetap terhitung. COUNT(d.id_eksemplar)
--              mengabaikan NULL sehingga hanya eksemplar nyata yang dihitung,
--              sedangkan COUNT(*) setelah LEFT JOIN akan menggelembung
--              (total 117 baris, padahal eksemplar hanya 95).
--              COUNT(DISTINCT p.id_peminjaman) dipakai agar satu transaksi
--              dengan banyak eksemplar tidak terhitung berkali-kali.
-- Hasil diharapkan:
--   2026-10-05 | 10 | 13
--   2026-10-06 | 10 | 13
--   2026-10-12 | 10 | 14
--   2026-10-13 | 10 | 14
--   2026-10-19 | 10 | 13
--   2026-10-20 | 10 |  7
--   2026-10-22 | 10 |  7
--   2026-10-26 | 10 | 14
--   NULL       | 80 | 95   <- baris total dari WITH ROLLUP
-- ---------------------------------------------------------------------
SELECT p.tanggal_pinjam AS tanggal,
       COUNT(DISTINCT p.id_peminjaman) AS transaksi,
       COUNT(d.id_eksemplar) AS eksemplar_dipinjam
FROM peminjaman p
LEFT JOIN detail_peminjaman d ON d.id_peminjaman = p.id_peminjaman
GROUP BY p.tanggal_pinjam WITH ROLLUP;


-- ---------------------------------------------------------------------
-- KI-02  Judul buku paling sering dipinjam      [HAVING]
-- Pertanyaan : Judul mana yang dipinjam minimal 8 kali (eksemplar)?
-- Kelompok   : 8 judul lolos dari 12 judul
-- Mengapa HAVING : "minimal 8 kali" adalah syarat atas hasil agregat
--              COUNT(*), yang baru ada setelah baris dikelompokkan per judul.
--              WHERE hanya bisa menyaring baris mentah sebelum GROUP BY,
--              sehingga tidak bisa dipakai untuk syarat ini.
-- Hasil diharapkan:
--   B004 | Jaringan Komputer Praktis      | Jaringan   | 10
--   B006 | Laskar Pelangi Lampung         | Fiksi      |  9
--   B007 | Matematika Dasar SMA           | Pendidikan |  9
--   B005 | Sejarah Kerajaan Nusantara     | Sejarah    |  8
--   B008 | Ekonomi Mikro Terapan          | Ekonomi    |  8
--   B009 | Resep Nusantara Rumahan        | Kuliner    |  8
--   B011 | Pengantar Statistika           | Pendidikan |  8
--   B012 | Kumpulan Cerita Rakyat Sumatra | Fiksi      |  8
-- ---------------------------------------------------------------------
SELECT b.id_buku, b.judul_buku, b.kategori_buku,
       COUNT(*) AS kali_dipinjam
FROM detail_peminjaman d
JOIN eksemplar e ON e.id_eksemplar = d.id_eksemplar
JOIN buku b ON b.id_buku = e.id_buku
GROUP BY b.id_buku, b.judul_buku, b.kategori_buku
HAVING COUNT(*) >= 8
ORDER BY kali_dipinjam DESC, b.id_buku;


-- ---------------------------------------------------------------------
-- KI-03  Beban kerja petugas pada transaksi peminjaman
-- Pertanyaan : Berapa transaksi peminjaman yang dicatat tiap petugas?
-- Kelompok   : 6 petugas (termasuk kepala perpustakaan yang belum mencatat)
-- Catatan    : LEFT JOIN dari petugas supaya PET-005 tetap tampil dengan 0.
--              COUNT(p.id_peminjaman) menghitung nilai bukan NULL, jadi
--              petugas tanpa transaksi bernilai 0, bukan 1 (bandingkan
--              dengan COUNT(*) yang akan menghitung baris kosong hasil
--              LEFT JOIN sebagai 1).
-- Hasil diharapkan (jumlah total = 80):
--   PET-001 | Siti Rahma      | Petugas Perpustakaan          | Aktif       | 25
--   PET-002 | Rudi Hartono    | Petugas Perpustakaan          | Aktif       | 22
--   PET-003 | Maya Lestari    | Petugas Perpustakaan          | Aktif       | 14
--   PET-006 | Ayu Safitri     | Petugas Perpustakaan          | Aktif       | 13
--   PET-004 | Dedi Kurniawan  | Petugas Perpustakaan          | Tidak Aktif |  6
--   PET-005 | Hendra Wijaya   | Kepala/Pengelola Perpustakaan | Aktif       |  0
-- ---------------------------------------------------------------------
SELECT t.kode_petugas, t.nama_petugas, t.peran_petugas, t.status_petugas,
       COUNT(p.id_peminjaman) AS transaksi
FROM petugas t
LEFT JOIN peminjaman p ON p.id_petugas = t.id_petugas
GROUP BY t.id_petugas, t.kode_petugas, t.nama_petugas, t.peran_petugas, t.status_petugas
ORDER BY transaksi DESC, t.kode_petugas;


-- ---------------------------------------------------------------------
-- KI-04  Anggota dengan denda besar              [HAVING]
-- Pertanyaan : Anggota mana yang total dendanya lebih dari Rp50.000, dan
--              berapa yang masih belum dibayar?
-- Kelompok   : 4 anggota lolos dari 8 anggota yang pernah kena denda
-- Mengapa HAVING : syaratnya atas SUM(nominal_denda) per anggota, hasil
--              agregat yang tidak tersedia saat WHERE dievaluasi.
-- Hasil diharapkan:
--   A005 | Hasan Basri        | 3 | 104000 | 64000
--   A004 | Dewi Kartika Sari  | 3 |  88000 | 72000
--   A007 | Fajar Nugraha      | 3 |  64000 | 48000
--   A008 | Intan Permata Dewi | 3 |  64000 | 16000
-- (kolom: nomor, nama, jumlah denda, total denda, tunggakan)
-- ---------------------------------------------------------------------
SELECT a.nomor_anggota, a.nama_anggota,
       COUNT(*) AS jumlah_denda,
       SUM(dn.nominal_denda) AS total_denda,
       SUM(CASE WHEN dn.status_bayar = 'Belum Dibayar'
                THEN dn.nominal_denda ELSE 0 END) AS tunggakan
FROM denda dn
JOIN pengembalian g ON g.id_pengembalian = dn.id_pengembalian
JOIN peminjaman p ON p.id_peminjaman = g.id_peminjaman
JOIN anggota a ON a.nomor_anggota = p.nomor_anggota
GROUP BY a.nomor_anggota, a.nama_anggota
HAVING SUM(dn.nominal_denda) > 50000
ORDER BY total_denda DESC, a.nomor_anggota;


-- ---------------------------------------------------------------------
-- KI-05  Ketersediaan eksemplar per kategori     [WITH ROLLUP]
-- Pertanyaan : Untuk tiap kategori buku, berapa eksemplar yang tersedia,
--              sedang dipinjam, dan dalam perbaikan, serta totalnya?
-- Kelompok   : 9 kategori + 1 baris total
-- Hasil diharapkan (kategori | total | tersedia | dipinjam | perbaikan):
--   Basis Data  | 4 | 1 | 3 | 0
--   Ekonomi     | 4 | 2 | 2 | 0
--   Fiksi       | 8 | 4 | 4 | 0
--   Jaringan    | 4 | 2 | 2 | 0
--   Kuliner     | 4 | 2 | 2 | 0
--   Pemrograman | 9 | 5 | 3 | 1
--   Pendidikan  | 8 | 3 | 5 | 0
--   Psikologi   | 4 | 2 | 2 | 0
--   Sejarah     | 4 | 1 | 3 | 0
--   NULL        | 49 | 22 | 26 | 1   <- baris total dari WITH ROLLUP
-- Cek silang: 22 + 26 + 1 = 49.
-- ---------------------------------------------------------------------
SELECT b.kategori_buku AS kategori,
       COUNT(*) AS total_eksemplar,
       SUM(CASE WHEN e.status_eksemplar = 'Tersedia' THEN 1 ELSE 0 END) AS tersedia,
       SUM(CASE WHEN e.status_eksemplar = 'Dipinjam' THEN 1 ELSE 0 END) AS dipinjam,
       SUM(CASE WHEN e.status_eksemplar = 'Dalam Perbaikan' THEN 1 ELSE 0 END) AS dalam_perbaikan
FROM eksemplar e
JOIN buku b ON b.id_buku = e.id_buku
GROUP BY b.kategori_buku WITH ROLLUP;


-- ---------------------------------------------------------------------
-- KI-06  Lama peminjaman per kategori buku
-- Pertanyaan : Berapa lama (hari) buku tiap kategori dipinjam sebelum
--              dikembalikan? (jumlah, rata-rata, tercepat, terlama)
-- Kelompok   : 9 kategori (69 pengembalian)
-- Fungsi     : COUNT, AVG, MIN, MAX atas selisih hari
--              tanggal_pengembalian - tanggal_pinjam.
-- Hasil diharapkan (kategori | kembali | rata2 | min | maks):
--   Basis Data  |  4 | 6.00 |  2 | 13
--   Ekonomi     |  6 | 4.33 |  2 |  9
--   Fiksi       | 13 | 5.54 |  2 | 13
--   Jaringan    |  8 | 4.75 |  2 | 10
--   Kuliner     |  6 | 5.00 |  2 |  7
--   Pemrograman | 11 | 7.91 |  3 | 13
--   Pendidikan  | 12 | 5.17 |  2 | 13
--   Psikologi   |  4 | 8.75 |  7 | 10
--   Sejarah     |  5 | 4.80 |  3 |  8
-- Cek silang: 4+6+13+8+6+11+12+4+5 = 69 pengembalian.
-- ---------------------------------------------------------------------
SELECT b.kategori_buku AS kategori,
       COUNT(*) AS jumlah_kembali,
       ROUND(AVG(DATEDIFF(g.tanggal_pengembalian, p.tanggal_pinjam)), 2) AS rata_rata_hari,
       MIN(DATEDIFF(g.tanggal_pengembalian, p.tanggal_pinjam)) AS tercepat_hari,
       MAX(DATEDIFF(g.tanggal_pengembalian, p.tanggal_pinjam)) AS terlama_hari
FROM pengembalian g
JOIN peminjaman p ON p.id_peminjaman = g.id_peminjaman
JOIN eksemplar e ON e.id_eksemplar = g.id_eksemplar
JOIN buku b ON b.id_buku = e.id_buku
GROUP BY b.kategori_buku
ORDER BY b.kategori_buku;

-- =====================================================================
-- Selesai. Commit: git commit -m "p09: agregasi perpus"
-- =====================================================================
