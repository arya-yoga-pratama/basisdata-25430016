
USE kopma_016;

-- ---------------------------------------------------------------------
-- D.1  Menyiapkan mode ketat (wajib untuk semua kueri di bawah)
-- ---------------------------------------------------------------------
SET SESSION sql_mode = CONCAT(@@sql_mode, ',ONLY_FULL_GROUP_BY');

-- KI-00: Verifikasi data lanjutan sudah termuat.
-- Hasil diharapkan: nota = 30 | awal = 2026-09-01 08:00:00 | akhir = 2026-10-27 09:13:00
SELECT COUNT(*) AS nota, MIN(tgl_penjualan) AS awal, MAX(tgl_penjualan) AS akhir
FROM penjualan;


-- ---------------------------------------------------------------------
-- D.2  Total satu nota
-- ---------------------------------------------------------------------
-- KI-02: Berapa total belanja nota PJ-2609-0001?
-- Hasil diharapkan: PJ-2609-0001 | 10500.00
SELECT p.no_nota_penjualan,
       SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS jumlah
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
WHERE p.no_nota_penjualan = 'PJ-2609-0001'
GROUP BY p.id_penjualan, p.no_nota_penjualan;

-- Titik Analisis 1
-- Jika p.no_nota_penjualan dihapus dari GROUP BY, kueri berikut ditolak
-- dengan ERROR 1055 (isn't in GROUP BY):
--
--   SELECT p.no_nota_penjualan,
--          SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS jumlah
--   FROM penjualan p
--   JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
--   WHERE p.no_nota_penjualan = 'PJ-2609-0001'
--   GROUP BY p.id_penjualan;
--
-- Secara logika satu id_penjualan hanya punya satu no_nota_penjualan, tetapi
-- MariaDB tidak menelusuri ketergantungan antarkolom itu. Mode
-- ONLY_FULL_GROUP_BY menolak karena server tidak bisa menjamin nilai kolom
-- non-agregat tersebut tunggal untuk tiap kelompok. Lebih aman menuliskan
-- semua kolom non-agregat di SELECT juga di GROUP BY: hasilnya tidak
-- bergantung pada pilihan acak server, kueri tetap sah bila mode diubah, dan
-- pembaca langsung melihat tingkat pengelompokan yang dimaksud.


-- ---------------------------------------------------------------------
-- D.3  Laporan omzet harian dan bulanan (KI-01)
-- ---------------------------------------------------------------------
-- KI-01a: Omzet harian minggu pertama September 2026 + baris total.
-- Hasil diharapkan:
--   2026-09-01 | 1 |  10500.00
--   2026-09-02 | 2 |  59000.00
--   2026-09-04 | 1 |  14000.00
--   2026-09-07 | 1 |  11500.00
--   NULL       | 5 |  95000.00   <- baris total dari WITH ROLLUP
SELECT DATE(p.tgl_penjualan) AS tanggal,
       COUNT(DISTINCT p.id_penjualan) AS nota,
       SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
WHERE p.tgl_penjualan >= '2026-09-01' AND p.tgl_penjualan < '2026-09-08'
GROUP BY DATE(p.tgl_penjualan) WITH ROLLUP;

-- KI-01b: Omzet bulanan (September dan Oktober 2026) + baris total.
-- Hasil diharapkan:
--   2026-09 | 18 | 470500.00
--   2026-10 | 12 | 243500.00
--   NULL    | 30 | 714000.00
SELECT DATE_FORMAT(p.tgl_penjualan, '%Y-%m') AS bulan,
       COUNT(DISTINCT p.id_penjualan) AS nota,
       SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
GROUP BY DATE_FORMAT(p.tgl_penjualan, '%Y-%m') WITH ROLLUP;

-- Titik Analisis 2
-- Kueri memakai COUNT(DISTINCT p.id_penjualan), bukan COUNT(*), karena JOIN
-- ke detail_penjualan menghasilkan satu baris per BARANG, bukan per nota. Satu
-- nota dengan 3 jenis barang muncul 3 kali setelah JOIN. Pada data September:
-- COUNT(*) = 36 baris detail, COUNT(DISTINCT p.id_penjualan) = 18 nota.
-- Selisihnya muncul karena hubungan satu nota -> banyak detail (1:N).
-- Pembuktian:
-- Hasil diharapkan: baris_detail = 36 | nota = 18
SELECT COUNT(*) AS baris_detail,
       COUNT(DISTINCT p.id_penjualan) AS nota
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
WHERE p.tgl_penjualan >= '2026-09-01' AND p.tgl_penjualan < '2026-10-01';


-- ---------------------------------------------------------------------
-- D.4  Menyaring kelompok dengan HAVING
-- ---------------------------------------------------------------------
-- KI-03: Kasir yang melayani lebih dari 20 nota.
-- Hasil diharapkan: 0 baris (Empty set). Kasir terbanyak (K01, K02, K03)
-- hanya melayani 8 nota pada data ini, jadi tidak ada yang melewati 20.
SELECT pt.kode_petugas, pt.nama_petugas, COUNT(*) AS nota
FROM penjualan p
JOIN petugas pt ON pt.id_petugas = p.id_petugas
GROUP BY pt.id_petugas, pt.kode_petugas, pt.nama_petugas
HAVING COUNT(*) > 20;

-- KI-03 (ambang disesuaikan ke data): kasir yang melayani lebih dari 5 nota,
-- supaya HAVING terbukti menyaring kelompok.
-- Hasil diharapkan: K01 Dimas 8 | K02 Sari 8 | K03 Rina 8
SELECT pt.kode_petugas, pt.nama_petugas, COUNT(*) AS nota
FROM penjualan p
JOIN petugas pt ON pt.id_petugas = p.id_petugas
GROUP BY pt.id_petugas, pt.kode_petugas, pt.nama_petugas
HAVING COUNT(*) > 5;

-- KI-04: Barang dengan total qty terjual kurang dari 10.
-- Hasil diharapkan: 19 baris, dari ATK-005 Map Plastik (1) sampai
-- ATK-004 Penghapus (9) dan MKN-004 Wafer Cokelat (9).
SELECT b.kode_barang, b.nama_barang,
       SUM(d.qty_detail_penjualan) AS total_qty
FROM detail_penjualan d
JOIN barang b ON b.id_barang = d.id_barang
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
HAVING SUM(d.qty_detail_penjualan) < 10
ORDER BY total_qty, b.kode_barang;

-- Titik Analisis 3
-- Ketua meminta rata-rata belanja per nota UNTUK ANGGOTA SAJA.
-- Syarat "anggota saja" (p.id_anggota IS NOT NULL) ditulis di WHERE, bukan
-- HAVING. Urutan evaluasi MariaDB: FROM/JOIN -> WHERE -> GROUP BY -> fungsi
-- agregat -> HAVING -> SELECT -> ORDER BY. WHERE menyaring BARIS mentah
-- sebelum dikelompokkan, dan syarat ini tentang kolom biasa (id_anggota),
-- bukan tentang hasil agregat. HAVING dipakai hanya untuk syarat atas hasil
-- agregat (COUNT/SUM/AVG) setelah kelompok terbentuk. Menaruhnya di WHERE
-- juga lebih efisien: baris nota non-anggota dibuang lebih awal. Di HAVING,
-- kolom id_anggota harus ikut di GROUP BY agar lolos ONLY_FULL_GROUP_BY.
-- Rata-rata per nota dihitung bertahap: total per nota dahulu (subkueri),
-- baru AVG atas total-total itu. AVG langsung atas baris detail akan
-- menghasilkan rata-rata per BARIS barang, bukan per nota.
-- Hasil diharapkan: jumlah_nota_anggota = 24 | rata_rata_per_nota = 24937.50
SELECT COUNT(*) AS jumlah_nota_anggota,
       AVG(per_nota.total_nota) AS rata_rata_per_nota
FROM (
    SELECT p.id_penjualan,
           SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS total_nota
    FROM penjualan p
    JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
    WHERE p.id_anggota IS NOT NULL
    GROUP BY p.id_penjualan
) AS per_nota;


-- ---------------------------------------------------------------------
-- E.1  Total nota dengan diskon 5% untuk anggota aktif (AB-02)
-- ---------------------------------------------------------------------
-- Aturan: pembeli yang anggota AKTIF mendapat diskon 5% dari total nota.
-- Non-anggota (id_anggota NULL) dan anggota nonaktif tidak mendapat diskon.
-- Total per nota dihitung dulu di tingkat nota (CTE total_nota), baru
-- digabung dengan penjualan dan anggota supaya tidak terjadi omzet berlipat.

-- KI-06a: Semua nota lengkap dengan diskon, total bayar, dan kembalian.
-- Hasil diharapkan: 30 baris. Contoh:
--   PJ-2609-0001 | aktif    | 10500.00 | 525.00 |  9975.00 | 20000.00 | 10025.00
--   PJ-2609-0004 | NULL     | 14000.00 |   0.00 | 14000.00 | 14000.00 |     0.00
--   PJ-2609-0005 | nonaktif | 11500.00 |   0.00 | 11500.00 | 20000.00 |  8500.00
WITH total_nota AS (
    SELECT id_penjualan,
           SUM(qty_detail_penjualan * harga_satuan_detail_penjualan) AS total_kotor
    FROM detail_penjualan
    GROUP BY id_penjualan
),
hitung AS (
    SELECT p.no_nota_penjualan,
           a.status_anggota,
           t.total_kotor,
           IF(a.status_anggota = 'aktif', ROUND(t.total_kotor * 0.05, 2), 0) AS diskon,
           p.bayar_penjualan
    FROM penjualan p
    JOIN total_nota t ON t.id_penjualan = p.id_penjualan
    LEFT JOIN anggota a ON a.id_anggota = p.id_anggota
)
SELECT no_nota_penjualan,
       status_anggota,
       total_kotor,
       diskon,
       total_kotor - diskon AS total_bayar,
       bayar_penjualan,
       bayar_penjualan - (total_kotor - diskon) AS kembalian
FROM hitung
ORDER BY no_nota_penjualan;

-- KI-06b: Nota yang kembaliannya lebih dari Rp4.000.
-- Hasil diharapkan: 12 baris:
--   PJ-2609-0001 | 10025.00      PJ-2609-0013 |  7200.00
--   PJ-2609-0002 |  4100.00      PJ-2609-0014 |  5300.00
--   PJ-2609-0003 |  4850.00      PJ-2609-0017 |  9000.00
--   PJ-2609-0005 |  8500.00      PJ-2610-0003 |  8425.00
--   PJ-2609-0006 |  6800.00      PJ-2610-0011 |  8000.00
--   PJ-2609-0009 |  7000.00      PJ-2610-0012 |  4400.00
-- (PJ-2609-0010 dan PJ-2609-0015 kembaliannya tepat 4000.00, tidak lolos
--  karena syaratnya "lebih dari", bukan "sama dengan atau lebih".)
WITH total_nota AS (
    SELECT id_penjualan,
           SUM(qty_detail_penjualan * harga_satuan_detail_penjualan) AS total_kotor
    FROM detail_penjualan
    GROUP BY id_penjualan
),
hitung AS (
    SELECT p.no_nota_penjualan,
           a.status_anggota,
           t.total_kotor,
           IF(a.status_anggota = 'aktif', ROUND(t.total_kotor * 0.05, 2), 0) AS diskon,
           p.bayar_penjualan
    FROM penjualan p
    JOIN total_nota t ON t.id_penjualan = p.id_penjualan
    LEFT JOIN anggota a ON a.id_anggota = p.id_anggota
)
SELECT no_nota_penjualan,
       status_anggota,
       total_kotor,
       diskon,
       total_kotor - diskon AS total_bayar,
       bayar_penjualan,
       bayar_penjualan - (total_kotor - diskon) AS kembalian
FROM hitung
WHERE bayar_penjualan - (total_kotor - diskon) > 4000
ORDER BY no_nota_penjualan;


-- ---------------------------------------------------------------------
-- E.2  Omzet per kategori barang per bulan dengan WITH ROLLUP
-- ---------------------------------------------------------------------
-- KI-07a: Omzet per bulan dan kategori + subtotal bulan + total keseluruhan.
-- Hasil diharapkan: 9 baris
--   2026-09 | ATK     | 209500.00
--   2026-09 | makanan | 186000.00
--   2026-09 | minuman |  75000.00
--   2026-09 | NULL    | 470500.00   <- subtotal September
--   2026-10 | ATK     |  94000.00
--   2026-10 | makanan |  89500.00
--   2026-10 | minuman |  60000.00
--   2026-10 | NULL    | 243500.00   <- subtotal Oktober
--   NULL    | NULL    | 714000.00   <- total seluruh bulan dan kategori
--
-- Arti NULL dari WITH ROLLUP:
--   * kategori NULL, bulan terisi  : baris SUBTOTAL untuk bulan itu
--                                    (semua kategori dijumlahkan).
--   * bulan NULL, kategori NULL    : baris TOTAL KESELURUHAN
--                                    (semua bulan dan semua kategori).
-- NULL di sini BUKAN data kosong, melainkan penanda "level ini digulung".
-- kategori_barang dan tgl_penjualan sama-sama NOT NULL, jadi setiap NULL pada
-- keluaran ini pasti berasal dari ROLLUP.
SELECT DATE_FORMAT(p.tgl_penjualan, '%Y-%m') AS bulan,
       b.kategori_barang AS kategori,
       SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
FROM penjualan p
JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
JOIN barang b ON b.id_barang = d.id_barang
GROUP BY DATE_FORMAT(p.tgl_penjualan, '%Y-%m'), b.kategori_barang WITH ROLLUP;

-- KI-07b: Versi yang mudah dibaca (NULL diberi label) untuk laporan.
-- Label diberikan di kueri luar supaya tidak melanggar ONLY_FULL_GROUP_BY.
-- Hasil diharapkan: sama dengan KI-07a, dengan NULL diganti
-- 'SUBTOTAL BULAN' dan 'TOTAL SEMUA'.
SELECT IF(r.bulan IS NULL, 'TOTAL SEMUA', r.bulan) AS bulan,
       IF(r.kategori IS NULL,
          IF(r.bulan IS NULL, 'TOTAL SEMUA', 'SUBTOTAL BULAN'),
          r.kategori) AS kategori,
       r.omzet
FROM (
    SELECT DATE_FORMAT(p.tgl_penjualan, '%Y-%m') AS bulan,
           b.kategori_barang AS kategori,
           SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
    FROM penjualan p
    JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
    JOIN barang b ON b.id_barang = d.id_barang
    GROUP BY DATE_FORMAT(p.tgl_penjualan, '%Y-%m'), b.kategori_barang WITH ROLLUP
) AS r
ORDER BY r.bulan IS NULL, r.bulan, r.kategori IS NULL, r.kategori;

