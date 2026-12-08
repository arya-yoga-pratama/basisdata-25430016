USE kopma_016;

-- Aktifkan mode ONLY_FULL_GROUP_BY (syarat modul; default XAMPP/MariaDB belum menyalakannya)
-- Berlaku per sesi: jalankan ulang tiap kali membuka Shell / koneksi baru.
SET SESSION sql_mode = CONCAT_WS(',', @@SESSION.sql_mode, 'ONLY_FULL_GROUP_BY');
SELECT @@SESSION.sql_mode AS sql_mode_aktif;


-- =====================================================================
-- D.1  INNER JOIN: Barang Terlaris (KI-02)
-- Jalur ERD: barang -> detail_penjualan -> penjualan  [J1 + J2]
-- =====================================================================

-- Langkah 1: 5 barang terlaris bulan Oktober 2026
SELECT b.kode_barang, b.nama_barang, SUM(d.qty_detail_penjualan) AS terjual
FROM detail_penjualan d
JOIN barang     b ON b.id_barang     = d.id_barang
JOIN penjualan  p ON p.id_penjualan  = d.id_penjualan
WHERE p.tgl_penjualan >= '2026-10-01'
  AND p.tgl_penjualan <  '2026-11-01'
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
ORDER BY terjual DESC
LIMIT 5;

-- Titik Analisis 1: informasi untuk petugas gudang.
-- Barang yang stoknya di bawah batas minimum, berapa terjual di Oktober,
-- dan apakah sudah ada pesanan pembelian yang masih berstatus 'dipesan'.
-- Jalur ERD: barang -> detail_penjualan -> penjualan (laku)  &  barang -> detail_pembelian -> pembelian -> pemasok (pesanan)
SELECT b.kode_barang,
       b.nama_barang,
       b.stok_barang,
       b.stok_min_barang,
       (b.stok_min_barang - b.stok_barang) AS kekurangan,
       COALESCE((SELECT SUM(d.qty_detail_penjualan)
                 FROM detail_penjualan d
                 JOIN penjualan p ON p.id_penjualan = d.id_penjualan
                 WHERE d.id_barang = b.id_barang
                   AND p.tgl_penjualan >= '2026-10-01'
                   AND p.tgl_penjualan <  '2026-11-01'), 0) AS terjual_okt,
       COALESCE((SELECT SUM(dp.qty_detail_pembelian)
                 FROM detail_pembelian dp
                 JOIN pembelian pb ON pb.id_pembelian = dp.id_pembelian
                 WHERE dp.id_barang = b.id_barang
                   AND pb.status_pembelian = 'dipesan'), 0) AS qty_sedang_dipesan
FROM barang b
WHERE b.stok_barang < b.stok_min_barang
ORDER BY terjual_okt DESC, kekurangan DESC;


-- =====================================================================
-- D.2  JOIN Tiga Tabel: Anggota Belanja Terbesar (KI-04)
-- Jalur ERD: anggota -> penjualan -> detail_penjualan  [J3 + J2]
-- =====================================================================

-- Langkah 3: 5 anggota dengan belanja terbesar
SELECT a.no_anggota, a.nama_anggota,
       COUNT(DISTINCT p.id_penjualan) AS nota,
       SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS belanja
FROM anggota a
JOIN penjualan p        ON p.id_anggota    = a.id_anggota
JOIN detail_penjualan d ON d.id_penjualan  = p.id_penjualan
GROUP BY a.id_anggota, a.no_anggota, a.nama_anggota
ORDER BY belanja DESC
LIMIT 5;


-- =====================================================================
-- D.3  LEFT JOIN: Data Tanpa Pasangan
-- Jalur ERD: barang -> detail_penjualan  [J1]
-- =====================================================================

-- Langkah 4: barang yang belum pernah terjual
-- (syarat ditulis di HAVING karena yang dicari adalah kelompok dengan hitungan nol)
SELECT b.kode_barang, b.nama_barang, COUNT(d.id_barang) AS baris_terjual
FROM barang b
LEFT JOIN detail_penjualan d ON b.id_barang = d.id_barang
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
HAVING COUNT(d.id_barang) = 0;

-- Langkah 5: ganti COUNT(d.id_barang) menjadi COUNT(*)
-- Hasil yang diharapkan: barang tanpa penjualan TIDAK muncul lagi (hitungannya jadi 1, bukan 0)
SELECT b.kode_barang, b.nama_barang, COUNT(*) AS baris_terjual
FROM barang b
LEFT JOIN detail_penjualan d ON b.id_barang = d.id_barang
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
HAVING COUNT(*) = 0;

-- Titik Analisis 2 (pembuktian): tampilkan hitungan kedua versi berdampingan
SELECT b.kode_barang, b.nama_barang,
       COUNT(*)           AS count_bintang,
       COUNT(d.id_barang) AS count_kolom
FROM barang b
LEFT JOIN detail_penjualan d ON b.id_barang = d.id_barang
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
HAVING COUNT(d.id_barang) = 0;


-- =====================================================================
-- D.4  Membuktikan Perkalian Kartesius
-- =====================================================================

-- Langkah 6a: JOIN tanpa syarat (perkalian Kartesius)
SELECT COUNT(*) AS baris_kartesius FROM penjualan, detail_penjualan;

-- Langkah 6b: jumlah baris masing-masing tabel sebagai pembanding
SELECT (SELECT COUNT(*) FROM penjualan)        AS baris_penjualan,
       (SELECT COUNT(*) FROM detail_penjualan) AS baris_detail,
       (SELECT COUNT(*) FROM penjualan) * (SELECT COUNT(*) FROM detail_penjualan) AS hasil_kali;

-- Langkah 6c: tambahkan syarat penggabungan, jalankan ulang
SELECT COUNT(*) AS baris_join_benar
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan;

-- (Langkah 7: simpan berkas ini sebagai p10_join_kopma_016.sql, lalu commit dengan pesan "p10: join kopma")


-- =====================================================================
-- E.1  LATIHAN 1
-- Semua nota Oktober + nama kasir + nama anggota.
-- Pembeli tanpa keanggotaan (id_anggota NULL) tetap tampil, ditulis "Umum".
-- Jalur ERD: penjualan -> petugas [J4] (INNER JOIN, id_petugas NOT NULL)
--            penjualan -> anggota [J3] (LEFT JOIN, id_anggota boleh NULL)
-- =====================================================================
SELECT p.no_nota_penjualan           AS no_nota,
       p.tgl_penjualan               AS tgl_nota,
       pt.nama_petugas               AS kasir,
       COALESCE(a.nama_anggota, 'Umum') AS pembeli
FROM penjualan p
JOIN      petugas pt ON pt.id_petugas = p.id_petugas
LEFT JOIN anggota a  ON a.id_anggota  = p.id_anggota
WHERE p.tgl_penjualan >= '2026-10-01'
  AND p.tgl_penjualan <  '2026-11-01'
ORDER BY p.tgl_penjualan;

-- E.1 pembuktian: kalau anggota di-JOIN biasa (INNER), nota "Umum" hilang
SELECT COUNT(*) AS nota_okt_inner_join
FROM penjualan p
JOIN petugas pt ON pt.id_petugas = p.id_petugas
JOIN anggota a  ON a.id_anggota  = p.id_anggota
WHERE p.tgl_penjualan >= '2026-10-01'
  AND p.tgl_penjualan <  '2026-11-01';

SELECT COUNT(*) AS nota_okt_left_join
FROM penjualan p
JOIN      petugas pt ON pt.id_petugas = p.id_petugas
LEFT JOIN anggota a  ON a.id_anggota  = p.id_anggota
WHERE p.tgl_penjualan >= '2026-10-01'
  AND p.tgl_penjualan <  '2026-11-01';


-- =====================================================================
-- E.2  LATIHAN 2 - Membuktikan AB-04
-- Nota yang memuat Pulpen Gel 0.5 (ATK-001) sebelum dan sesudah 15 Oktober 2026:
-- bandingkan harga_satuan_detail_penjualan (harga SAAT transaksi)
-- dengan harga_jual_barang (harga SAAT INI).
-- Jalur ERD: barang -> detail_penjualan -> penjualan  [J1 + J2]
-- =====================================================================
SELECT p.no_nota_penjualan                  AS no_nota,
       p.tgl_penjualan                      AS tgl_nota,
       CASE WHEN p.tgl_penjualan < '2026-10-15'
            THEN 'Sebelum 15 Okt'
            ELSE 'Sesudah 15 Okt' END       AS periode,
       b.nama_barang,
       d.qty_detail_penjualan               AS qty,
       d.harga_satuan_detail_penjualan      AS harga_saat_transaksi,
       b.harga_jual_barang                  AS harga_sekarang,
       (b.harga_jual_barang - d.harga_satuan_detail_penjualan) AS selisih
FROM detail_penjualan d
JOIN penjualan p ON p.id_penjualan = d.id_penjualan
JOIN barang    b ON b.id_barang    = d.id_barang
WHERE b.kode_barang = 'ATK-001'
ORDER BY p.tgl_penjualan;
