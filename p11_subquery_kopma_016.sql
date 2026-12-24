USE kopma_016;

-- Aktifkan ONLY_FULL_GROUP_BY (berlaku per sesi; ulangi tiap buka Shell baru)
SET SESSION sql_mode = CONCAT_WS(',', @@SESSION.sql_mode, 'ONLY_FULL_GROUP_BY');
SELECT @@SESSION.sql_mode AS sql_mode_aktif;


-- =====================================================================
-- D.1  SUBQUERY SKALAR
-- Barang yang harga jualnya di atas rata-rata semua barang.
-- Subquery dalam kurung hanya mengembalikan SATU nilai (rata-rata), jadi boleh dipakai
-- dengan operator pembanding biasa (>).
-- Catatan: nama_barang ditambahkan sebagai pengurut kedua supaya urutan barang
-- dengan harga sama selalu tetap (hasil lebih mudah dicocokkan).
-- =====================================================================

-- (bantu baca hasil) nilai rata-rata yang dipakai subquery
SELECT AVG(harga_jual_barang) AS rata_harga FROM barang;

-- Langkah 1
SELECT kode_barang, nama_barang, harga_jual_barang
FROM barang
WHERE harga_jual_barang > (SELECT AVG(harga_jual_barang) FROM barang)
ORDER BY harga_jual_barang DESC, nama_barang;


-- =====================================================================
-- D.2  NOT IN DIBANDINGKAN NOT EXISTS
-- Anggota yang tidak pernah berbelanja.
-- =====================================================================

-- Bukti sumber masalah: kolom penjualan.id_anggota BOLEH NULL (pembeli umum, AB-02)
SELECT COUNT(*) AS nota_tanpa_anggota FROM penjualan WHERE id_anggota IS NULL;

-- Langkah 2, Cara 1: NOT IN  (hasil: 0 baris -> SALAH)
SELECT no_anggota, nama_anggota
FROM anggota
WHERE id_anggota NOT IN (SELECT id_anggota FROM penjualan);

-- Langkah 2, Cara 2: NOT EXISTS  (hasil benar)
SELECT a.no_anggota, a.nama_anggota, a.status_anggota
FROM anggota a
WHERE NOT EXISTS (SELECT 1 FROM penjualan p WHERE p.id_anggota = a.id_anggota);

-- ---------------------------------------------------------------------
-- Titik Analisis 1: perbaiki Cara 1 TANPA mengganti NOT IN.
-- Buang NULL dari daftar yang dibandingkan, di dalam subquery.
-- Hasil sekarang sama dengan Cara 2.
-- ---------------------------------------------------------------------
SELECT no_anggota, nama_anggota
FROM anggota
WHERE id_anggota NOT IN (SELECT id_anggota
                         FROM penjualan
                         WHERE id_anggota IS NOT NULL);


-- =====================================================================
-- D.3  TABEL TURUNAN (DERIVED TABLE)
-- Rata-rata total per nota. Total per nota dihitung dulu di tabel turunan,
-- baru dirata-ratakan di kueri luar. Tabel turunan WAJIB diberi alias (AS t).
-- =====================================================================

-- Langkah 3
SELECT ROUND(AVG(t.total), 0) AS rata_nota
FROM (SELECT d.id_penjualan,
             SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS total
      FROM detail_penjualan d
      GROUP BY d.id_penjualan) AS t;

-- ---------------------------------------------------------------------
-- Titik Analisis 2: kenapa AVG(qty * harga) langsung pada tabel detail SALAH
-- untuk "rata-rata per nota"?  Satu nota punya banyak baris detail, jadi
-- AVG di sini merata-ratakan per BARIS DETAIL, bukan per NOTA.
-- ---------------------------------------------------------------------
SELECT AVG(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS rata_per_baris_detail
FROM detail_penjualan d;

-- Pembanding jumlah satuan yang dirata-ratakan (nota vs baris detail)
SELECT (SELECT COUNT(DISTINCT id_penjualan) FROM detail_penjualan) AS jumlah_nota,
       (SELECT COUNT(*) FROM detail_penjualan)                     AS jumlah_baris_detail;


-- =====================================================================
-- D.4  OPERASI HIMPUNAN
-- Kedua SELECT harus punya jumlah dan urutan kolom yang sama.
-- =====================================================================

-- Langkah 4a: barang yang dibeli dari pemasok DAN pernah terjual (INTERSECT)
SELECT id_barang FROM detail_pembelian
INTERSECT
SELECT id_barang FROM detail_penjualan;

-- Langkah 4b: barang yang dibeli tetapi belum pernah terjual (EXCEPT)
SELECT id_barang FROM detail_pembelian
EXCEPT
SELECT id_barang FROM detail_penjualan;

-- Langkah 5: simpan berkas ini sebagai p11_subquery_kopma_016.sql,
--            lalu commit dengan pesan "p11: subquery kopma".

-- ---------------------------------------------------------------------
-- Titik Analisis 3: bandingkan hasil EXCEPT dengan LEFT JOIN Pertemuan 10
-- (barang yang belum pernah terjual).
-- ---------------------------------------------------------------------

-- Pembanding: LEFT JOIN dari Pertemuan 10 (bisa menampilkan nama barang, stok, dll.)
SELECT b.id_barang, b.kode_barang, b.nama_barang, COUNT(d.id_barang) AS baris_terjual
FROM barang b
LEFT JOIN detail_penjualan d ON b.id_barang = d.id_barang
GROUP BY b.id_barang, b.kode_barang, b.nama_barang
HAVING COUNT(d.id_barang) = 0
ORDER BY b.id_barang;

-- Pembanding: EXCEPT tapi dari tabel barang (semua barang, bukan hanya yang pernah dibeli)
SELECT id_barang FROM barang
EXCEPT
SELECT id_barang FROM detail_penjualan;


-- =====================================================================
-- E.1  LATIHAN 1
-- Tulis ulang kueri INTERSECT (D.4 langkah 4a) memakai IN dan memakai EXISTS.
-- Pastikan ketiganya menghasilkan baris yang sama.
-- =====================================================================

-- Versi 1: INTERSECT (asli)
SELECT id_barang FROM detail_pembelian
INTERSECT
SELECT id_barang FROM detail_penjualan
ORDER BY id_barang;

-- Versi 2: IN  (DISTINCT karena satu barang bisa dibeli berkali-kali)
SELECT DISTINCT id_barang
FROM detail_pembelian
WHERE id_barang IN (SELECT id_barang FROM detail_penjualan)
ORDER BY id_barang;

-- Versi 3: EXISTS (subquery berkorelasi; dp.id_barang menyambung ke kueri luar)
SELECT DISTINCT dp.id_barang
FROM detail_pembelian dp
WHERE EXISTS (SELECT 1 FROM detail_penjualan d WHERE d.id_barang = dp.id_barang)
ORDER BY dp.id_barang;

-- Pembuktian ketiganya sama: selisih dua arah harus kosong (Empty set)
SELECT DISTINCT id_barang
FROM detail_pembelian
WHERE id_barang IN (SELECT id_barang FROM detail_penjualan)
EXCEPT
SELECT DISTINCT dp.id_barang
FROM detail_pembelian dp
WHERE EXISTS (SELECT 1 FROM detail_penjualan d WHERE d.id_barang = dp.id_barang);

SELECT DISTINCT dp.id_barang
FROM detail_pembelian dp
WHERE EXISTS (SELECT 1 FROM detail_penjualan d WHERE d.id_barang = dp.id_barang)
EXCEPT
SELECT DISTINCT id_barang
FROM detail_pembelian
WHERE id_barang IN (SELECT id_barang FROM detail_penjualan);


-- =====================================================================
-- E.2  LATIHAN 2
-- Daftar kontak gabungan anggota dan pemasok (nama, telepon/HP, jenis),
-- diurutkan berdasarkan nama, memakai UNION ALL.
-- Kolom kedua SELECT mengikuti jumlah, urutan, dan tipe kolom SELECT pertama.
-- ORDER BY di akhir berlaku untuk seluruh hasil gabungan dan memakai alias SELECT pertama.
-- COALESCE mengganti NULL (kontak kosong) dengan tanda '-'.
-- =====================================================================
SELECT nama_anggota                      AS nama,
       COALESCE(no_hp_anggota, '-')      AS telepon_hp,
       'Anggota'                         AS jenis
FROM anggota
UNION ALL
SELECT nama_pemasok,
       COALESCE(telepon_pemasok, '-'),
       'Pemasok'
FROM pemasok
ORDER BY nama;

-- Pembuktian jumlah baris: 30 anggota + 30 pemasok = 60 baris (UNION ALL tidak membuang apa pun)
SELECT (SELECT COUNT(*) FROM anggota) AS jumlah_anggota,
       (SELECT COUNT(*) FROM pemasok) AS jumlah_pemasok,
       (SELECT COUNT(*) FROM anggota) + (SELECT COUNT(*) FROM pemasok) AS total_diharapkan;

-- Pembanding UNION (tanpa ALL): kalau tidak ada nama kembar antar tabel, jumlahnya tetap 60
SELECT COUNT(*) AS jumlah_union
FROM (SELECT nama_anggota AS nama, 'Anggota' AS jenis FROM anggota
      UNION
      SELECT nama_pemasok, 'Pemasok' FROM pemasok) AS u;

-- (Versi ringkas untuk screenshot: 15 baris pertama saja)
SELECT nama_anggota AS nama, COALESCE(no_hp_anggota, '-') AS telepon_hp, 'Anggota' AS jenis
FROM anggota
UNION ALL
SELECT nama_pemasok, COALESCE(telepon_pemasok, '-'), 'Pemasok'
FROM pemasok
ORDER BY nama
LIMIT 15;
