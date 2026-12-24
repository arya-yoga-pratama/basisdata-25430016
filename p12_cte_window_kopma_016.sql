USE kopma_016;

-- ---------------------------------------------------------------------
-- D.1 Peringkat omzet barang per kategori
-- PARTITION BY kategori_barang : peringkat diulang dari 1 di tiap kategori
-- ORDER BY omzet DESC          : omzet terbesar mendapat peringkat 1
-- ---------------------------------------------------------------------
WITH omzet_barang AS (
  SELECT b.kategori_barang, b.nama_barang,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM detail_penjualan d
  JOIN barang b ON b.id_barang = d.id_barang
  GROUP BY b.id_barang, b.kategori_barang, b.nama_barang
)
SELECT kategori_barang, nama_barang, omzet,
       RANK() OVER (PARTITION BY kategori_barang ORDER BY omzet DESC) AS peringkat
FROM omzet_barang
ORDER BY kategori_barang, peringkat;

-- Titik Analisis 1: tepat SATU barang teratas per kategori (CTE kedua)
WITH omzet_barang AS (
  SELECT b.kategori_barang, b.nama_barang,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM detail_penjualan d
  JOIN barang b ON b.id_barang = d.id_barang
  GROUP BY b.id_barang, b.kategori_barang, b.nama_barang
),
peringkat_barang AS (
  SELECT kategori_barang, nama_barang, omzet,
         ROW_NUMBER() OVER (PARTITION BY kategori_barang
                            ORDER BY omzet DESC, nama_barang) AS peringkat
  FROM omzet_barang
)
SELECT kategori_barang, nama_barang, omzet
FROM peringkat_barang
WHERE peringkat = 1
ORDER BY kategori_barang;

-- ---------------------------------------------------------------------
-- D.2 CTE rekursif: tanggal tanpa penjualan, 1-14 Oktober 2026
-- ---------------------------------------------------------------------
WITH RECURSIVE kalender AS (
  SELECT DATE('2026-10-01') AS tgl_kalender
  UNION ALL
  SELECT tgl_kalender + INTERVAL 1 DAY FROM kalender
  WHERE tgl_kalender < '2026-10-14'
)
SELECT k.tgl_kalender, COUNT(p.id_penjualan) AS nota
FROM kalender k
LEFT JOIN penjualan p ON DATE(p.tgl_penjualan) = k.tgl_kalender
GROUP BY k.tgl_kalender
HAVING nota = 0
ORDER BY k.tgl_kalender;

-- Titik Analisis 2: bedakan "tutup" (Minggu) dan "buka tanpa penjualan"
WITH RECURSIVE kalender AS (
  SELECT DATE('2026-10-01') AS tgl_kalender
  UNION ALL
  SELECT tgl_kalender + INTERVAL 1 DAY FROM kalender
  WHERE tgl_kalender < '2026-10-14'
)
SELECT k.tgl_kalender,
       CASE WHEN DAYOFWEEK(k.tgl_kalender) = 1 THEN 'Tutup (Minggu)'
            ELSE 'Buka, tidak ada penjualan' END AS keterangan
FROM kalender k
LEFT JOIN penjualan p ON DATE(p.tgl_penjualan) = k.tgl_kalender
WHERE p.id_penjualan IS NULL
ORDER BY k.tgl_kalender;

-- ---------------------------------------------------------------------
-- D.3 Omzet harian, kumulatif, dan selisih, 1-10 Oktober 2026
-- ORDER BY tanggal : menentukan urutan penjumlahan dan baris "sebelumnya"
-- ---------------------------------------------------------------------
WITH harian AS (
  SELECT DATE(p.tgl_penjualan) AS tanggal,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM penjualan p
  JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
  WHERE p.tgl_penjualan >= '2026-10-01' AND p.tgl_penjualan < '2026-10-11'
  GROUP BY DATE(p.tgl_penjualan)
)
SELECT tanggal, omzet,
       SUM(omzet) OVER (ORDER BY tanggal) AS kumulatif,
       omzet - LAG(omzet) OVER (ORDER BY tanggal) AS selisih
FROM harian
ORDER BY tanggal;

-- Titik Analisis 3: selisih terhadap hari sebelumnya MENURUT KALENDER
WITH RECURSIVE kalender AS (
  SELECT DATE('2026-10-01') AS tgl_kalender
  UNION ALL
  SELECT tgl_kalender + INTERVAL 1 DAY FROM kalender
  WHERE tgl_kalender < '2026-10-10'
),
omzet_harian AS (
  SELECT DATE(p.tgl_penjualan) AS tanggal,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM penjualan p
  JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
  GROUP BY DATE(p.tgl_penjualan)
),
omzet_kalender AS (
  SELECT k.tgl_kalender AS tanggal, COALESCE(h.omzet, 0) AS omzet
  FROM kalender k
  LEFT JOIN omzet_harian h ON h.tanggal = k.tgl_kalender
)
SELECT tanggal, omzet,
       SUM(omzet) OVER (ORDER BY tanggal) AS kumulatif,
       omzet - LAG(omzet) OVER (ORDER BY tanggal) AS selisih
FROM omzet_kalender
ORDER BY tanggal;

-- ---------------------------------------------------------------------
-- E.1 Satu nota dengan belanja terbesar untuk setiap anggota
-- Jika nilainya sama, dipilih nota yang paling awal
-- ---------------------------------------------------------------------
WITH total_nota AS (
  SELECT p.id_penjualan, p.id_anggota, p.no_nota_penjualan, p.tgl_penjualan,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS total_belanja
  FROM penjualan p
  JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
  WHERE p.id_anggota IS NOT NULL
  GROUP BY p.id_penjualan, p.id_anggota, p.no_nota_penjualan, p.tgl_penjualan
),
urutan_nota_anggota AS (
  SELECT id_anggota, no_nota_penjualan, tgl_penjualan, total_belanja,
         ROW_NUMBER() OVER (PARTITION BY id_anggota
                            ORDER BY total_belanja DESC, tgl_penjualan) AS urutan
  FROM total_nota
)
SELECT a.no_anggota, a.nama_anggota, u.no_nota_penjualan,
       u.tgl_penjualan, u.total_belanja
FROM urutan_nota_anggota u
JOIN anggota a ON a.id_anggota = u.id_anggota
WHERE u.urutan = 1
ORDER BY u.total_belanja DESC, a.no_anggota;

-- ---------------------------------------------------------------------
-- E.2 Pangsa omzet tiap kategori terhadap total bulanan (%)
-- PARTITION BY bulan : total dihitung terpisah untuk tiap bulan
-- ---------------------------------------------------------------------
WITH omzet_kategori_bulanan AS (
  SELECT DATE_FORMAT(p.tgl_penjualan, '%Y-%m') AS bulan,
         b.kategori_barang,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM penjualan p
  JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
  JOIN barang b ON b.id_barang = d.id_barang
  GROUP BY DATE_FORMAT(p.tgl_penjualan, '%Y-%m'), b.kategori_barang
)
SELECT bulan, kategori_barang, omzet,
       SUM(omzet) OVER (PARTITION BY bulan) AS total_bulan,
       ROUND(100 * omzet / SUM(omzet) OVER (PARTITION BY bulan), 2) AS pangsa_persen
FROM omzet_kategori_bulanan
ORDER BY bulan, pangsa_persen DESC;
