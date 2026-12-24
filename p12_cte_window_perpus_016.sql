USE perpus_016;


-- =============================================================
-- LAPORAN 1: Peringkat buku paling sering dipinjam per kategori
-- RANK(): buku dengan jumlah pinjam sama mendapat peringkat sama.
-- =============================================================
WITH frekuensi_pinjam_buku AS (
    SELECT b.id_buku,
           b.kategori_buku,
           b.judul_buku,
           COUNT(*) AS total_dipinjam
    FROM detail_peminjaman d
    JOIN eksemplar e ON e.id_eksemplar = d.id_eksemplar
    JOIN buku b      ON b.id_buku = e.id_buku
    GROUP BY b.id_buku, b.kategori_buku, b.judul_buku
)
SELECT kategori_buku,
       judul_buku,
       total_dipinjam,
       RANK() OVER (
           PARTITION BY kategori_buku
           ORDER BY total_dipinjam DESC
       ) AS peringkat
FROM frekuensi_pinjam_buku
ORDER BY kategori_buku, peringkat, judul_buku;


-- =============================================================
-- LAPORAN 2: Total berjalan (kumulatif) denda per tanggal kembali
-- Mencakup denda yang sudah maupun belum dibayar.
-- =============================================================
WITH denda_harian AS (
    SELECT g.tanggal_pengembalian,
           SUM(dn.nominal_denda) AS total_denda
    FROM denda dn
    JOIN pengembalian g ON g.id_pengembalian = dn.id_pengembalian
    WHERE g.tanggal_pengembalian >= '2026-10-01'
      AND g.tanggal_pengembalian <  '2026-11-01'
    GROUP BY g.tanggal_pengembalian
)
SELECT tanggal_pengembalian,
       total_denda,
       SUM(total_denda) OVER (ORDER BY tanggal_pengembalian) AS denda_kumulatif
FROM denda_harian
ORDER BY tanggal_pengembalian;


-- =============================================================
-- LAPORAN 3: Perubahan jumlah transaksi peminjaman antarminggu
-- Minggu dimulai hari Senin. LAG() mengambil nilai minggu sebelumnya.
-- =============================================================
WITH peminjaman_mingguan AS (
    SELECT DATE_SUB(tanggal_pinjam,
                    INTERVAL WEEKDAY(tanggal_pinjam) DAY) AS awal_minggu,
           COUNT(*) AS jumlah_transaksi
    FROM peminjaman
    WHERE tanggal_pinjam >= '2026-10-01'
      AND tanggal_pinjam <  '2026-11-01'
    GROUP BY awal_minggu
),
perbandingan_mingguan AS (
    SELECT awal_minggu,
           jumlah_transaksi,
           LAG(jumlah_transaksi) OVER (ORDER BY awal_minggu) AS minggu_sebelumnya
    FROM peminjaman_mingguan
)
SELECT awal_minggu,
       jumlah_transaksi,
       minggu_sebelumnya,
       jumlah_transaksi - minggu_sebelumnya AS selisih,
       CASE
           WHEN minggu_sebelumnya IS NULL THEN 'Data awal'
           WHEN jumlah_transaksi > minggu_sebelumnya THEN 'Naik'
           WHEN jumlah_transaksi < minggu_sebelumnya THEN 'Turun'
           ELSE 'Tetap'
       END AS tren
FROM perbandingan_mingguan
ORDER BY awal_minggu;


-- =============================================================
-- LAPORAN 4: CTE rekursif - tanggal tanpa transaksi peminjaman
-- =============================================================
WITH RECURSIVE kalender_oktober AS (
    SELECT DATE('2026-10-01') AS tanggal
    UNION ALL
    SELECT tanggal + INTERVAL 1 DAY
    FROM kalender_oktober
    WHERE tanggal < '2026-10-31'
),
peminjaman_harian AS (
    SELECT tanggal_pinjam, COUNT(*) AS jumlah_pinjam
    FROM peminjaman
    GROUP BY tanggal_pinjam
),
pengembalian_harian AS (
    SELECT tanggal_pengembalian, COUNT(*) AS jumlah_kembali
    FROM pengembalian
    GROUP BY tanggal_pengembalian
)
SELECT k.tanggal,
       DAYNAME(k.tanggal)            AS hari,
       COALESCE(h.jumlah_pinjam, 0)  AS jumlah_pinjam,
       COALESCE(r.jumlah_kembali, 0) AS jumlah_kembali
FROM kalender_oktober k
LEFT JOIN peminjaman_harian h   ON h.tanggal_pinjam = k.tanggal
LEFT JOIN pengembalian_harian r ON r.tanggal_pengembalian = k.tanggal
WHERE h.tanggal_pinjam IS NULL
ORDER BY k.tanggal;


-- =============================================================
-- LAPORAN 5 (pendukung analisis): perbandingan ROW_NUMBER, RANK,
-- dan DENSE_RANK pada keaktifan anggota per jenis kelamin
-- =============================================================
WITH transaksi_per_anggota AS (
    SELECT a.nomor_anggota,
           a.nama_anggota,
           a.jenis_kelamin,
           COUNT(p.id_peminjaman) AS total_transaksi
    FROM anggota a
    JOIN peminjaman p ON p.nomor_anggota = a.nomor_anggota
    GROUP BY a.nomor_anggota, a.nama_anggota, a.jenis_kelamin
)
SELECT jenis_kelamin,
       nama_anggota,
       total_transaksi,
       ROW_NUMBER() OVER (
           PARTITION BY jenis_kelamin
           ORDER BY total_transaksi DESC, nomor_anggota
       ) AS nomor_urut,
       RANK() OVER (
           PARTITION BY jenis_kelamin
           ORDER BY total_transaksi DESC
       ) AS peringkat_rank,
       DENSE_RANK() OVER (
           PARTITION BY jenis_kelamin
           ORDER BY total_transaksi DESC
       ) AS peringkat_dense
FROM transaksi_per_anggota
ORDER BY jenis_kelamin, nomor_urut;
