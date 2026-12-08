USE perpus_016;

-- Aktifkan ONLY_FULL_GROUP_BY (berlaku per sesi; ulangi tiap buka Shell baru)
SET SESSION sql_mode = CONCAT_WS(',', @@SESSION.sql_mode, 'ONLY_FULL_GROUP_BY');
SELECT @@SESSION.sql_mode AS sql_mode_aktif;


-- =====================================================================
-- F-01  INNER JOIN 3 tabel + agregasi
-- Kebutuhan: 5 judul buku yang paling sering dipinjam.
-- Jalur ERD: detail_peminjaman -> eksemplar -> buku   [R4 + R5]
-- (Peminjaman dicatat per eksemplar, sedangkan yang ingin diketahui adalah per judul,
--  jadi harus naik dari eksemplar ke buku.)
-- Catatan: peringkat 4 sampai 8 seri di angka 8 kali; ORDER BY judul_buku sebagai
-- pemecah seri, jadi LIMIT 5 memotong seri secara alfabetis (bukan karena lebih "laris").
-- =====================================================================
SELECT b.id_buku,
       b.judul_buku,
       b.kategori_buku,
       COUNT(*) AS kali_dipinjam
FROM detail_peminjaman d
JOIN eksemplar e ON e.id_eksemplar = d.id_eksemplar
JOIN buku      b ON b.id_buku      = e.id_buku
GROUP BY b.id_buku, b.judul_buku, b.kategori_buku
ORDER BY kali_dipinjam DESC, b.judul_buku
LIMIT 5;


-- =====================================================================
-- F-02  INNER JOIN 3 tabel + agregasi
-- Kebutuhan: 5 anggota paling aktif (jumlah transaksi dan jumlah eksemplar dipinjam).
-- Jalur ERD: anggota -> peminjaman -> detail_peminjaman   [R1 + R3]
-- COUNT(DISTINCT ...) dipakai agar satu transaksi yang memuat banyak eksemplar
-- tidak terhitung berkali-kali sebagai transaksi.
-- =====================================================================
SELECT a.nomor_anggota,
       a.nama_anggota,
       COUNT(DISTINCT p.id_peminjaman) AS jumlah_transaksi,
       COUNT(*)                        AS eksemplar_dipinjam
FROM anggota a
JOIN peminjaman       p ON p.nomor_anggota = a.nomor_anggota
JOIN detail_peminjaman d ON d.id_peminjaman = p.id_peminjaman
GROUP BY a.nomor_anggota, a.nama_anggota
ORDER BY eksemplar_dipinjam DESC, a.nama_anggota
LIMIT 5;


-- =====================================================================
-- F-03  INNER JOIN 4 tabel + agregasi
-- Kebutuhan: anggota yang masih punya denda BELUM DIBAYAR, total nominal, dan jumlah denda.
-- Jalur ERD: anggota -> peminjaman -> pengembalian -> denda   [R1 + R6 + R8]
-- (pengembalian dihubungkan ke peminjaman lewat id_peminjaman; denda dihubungkan
--  ke pengembalian lewat id_pengembalian yang UNIQUE, jadi tidak ada baris ganda.)
-- =====================================================================
SELECT a.nomor_anggota,
       a.nama_anggota,
       COUNT(*)              AS jumlah_denda,
       SUM(dn.nominal_denda) AS total_belum_dibayar
FROM anggota a
JOIN peminjaman   p  ON p.nomor_anggota  = a.nomor_anggota
JOIN pengembalian pg ON pg.id_peminjaman = p.id_peminjaman
JOIN denda        dn ON dn.id_pengembalian = pg.id_pengembalian
WHERE dn.status_bayar = 'Belum Dibayar'
GROUP BY a.nomor_anggota, a.nama_anggota
ORDER BY total_belum_dibayar DESC, a.nama_anggota;


-- =====================================================================
-- F-04  INNER JOIN 5 tabel (tanpa agregasi)
-- Kebutuhan: daftar eksemplar yang masih dipinjam dan sudah lewat jatuh tempo
--            per tanggal acuan 2026-10-30 (data transaksi di berkas berakhir 26 Okt 2026).
-- Jalur ERD: detail_peminjaman -> peminjaman -> anggota
--            detail_peminjaman -> eksemplar -> buku   [R3 + R1 + R4 + R5]
-- LIMIT 10 supaya muat satu screenshot; hapus LIMIT untuk daftar lengkap.
-- =====================================================================
SELECT p.id_peminjaman,
       a.nama_anggota,
       b.judul_buku,
       e.kode_eksemplar,
       p.tanggal_jatuh_tempo,
       DATEDIFF('2026-10-30', p.tanggal_jatuh_tempo) AS hari_lewat
FROM detail_peminjaman d
JOIN peminjaman p ON p.id_peminjaman = d.id_peminjaman
JOIN anggota    a ON a.nomor_anggota = p.nomor_anggota
JOIN eksemplar  e ON e.id_eksemplar  = d.id_eksemplar
JOIN buku       b ON b.id_buku       = e.id_buku
WHERE d.status_detail = 'Dipinjam'
  AND p.tanggal_jatuh_tempo < '2026-10-30'
ORDER BY hari_lewat DESC, p.id_peminjaman, e.kode_eksemplar
LIMIT 10;


-- =====================================================================
-- F-05  LEFT JOIN + agregasi: data tanpa pasangan
-- Kebutuhan: anggota yang belum pernah meminjam buku.
-- Jalur ERD: anggota -> peminjaman   [R1], anggota di sisi kiri (semua baris dipertahankan)
-- Syarat "nol peminjaman" ditulis di HAVING (bukan WHERE) dan memakai
-- COUNT(p.id_peminjaman) agar NULL tidak ikut terhitung (lihat Modul 9).
-- =====================================================================
SELECT a.nomor_anggota,
       a.nama_anggota,
       a.status_anggota,
       COUNT(p.id_peminjaman) AS jumlah_peminjaman
FROM anggota a
LEFT JOIN peminjaman p ON p.nomor_anggota = a.nomor_anggota
GROUP BY a.nomor_anggota, a.nama_anggota, a.status_anggota
HAVING COUNT(p.id_peminjaman) = 0;


-- =====================================================================
-- F-06  LEFT JOIN 3 tabel + agregasi: data tanpa pasangan
-- Kebutuhan: eksemplar yang belum pernah dipinjam sama sekali, lengkap dengan judul bukunya.
-- Jalur ERD: buku -> eksemplar (INNER) lalu eksemplar -> detail_peminjaman (LEFT)   [R5 + R4]
-- Urutan JOIN penting: INNER JOIN dulu untuk menyambung eksemplar ke buku,
-- baru LEFT JOIN ke detail_peminjaman supaya eksemplar tanpa riwayat tidak hilang.
-- =====================================================================
SELECT b.judul_buku,
       e.kode_eksemplar,
       e.kondisi_eksemplar,
       e.status_eksemplar,
       COUNT(d.id_eksemplar) AS kali_dipinjam
FROM buku b
JOIN      eksemplar          e ON e.id_buku      = b.id_buku
LEFT JOIN detail_peminjaman  d ON d.id_eksemplar = e.id_eksemplar
GROUP BY b.id_buku, b.judul_buku, e.id_eksemplar, e.kode_eksemplar,
         e.kondisi_eksemplar, e.status_eksemplar
HAVING COUNT(d.id_eksemplar) = 0
ORDER BY b.judul_buku, e.kode_eksemplar;


-- =====================================================================
-- F-07  SELF JOIN
-- Kebutuhan: pasangan judul buku dari penerbit yang sama (untuk rak/promosi koleksi serumpun).
-- Jalur ERD: buku -> buku (tabel yang sama dua kali, alias b1 dan b2, dihubungkan lewat penerbit_buku)
-- b1.id_buku < b2.id_buku: membuang pasangan dengan dirinya sendiri (B001-B001)
-- dan pasangan terbalik (B002-B001 kalau B001-B002 sudah ada).
-- =====================================================================
SELECT b1.penerbit_buku,
       b1.judul_buku AS buku_1,
       b2.judul_buku AS buku_2
FROM buku b1
JOIN buku b2 ON b2.penerbit_buku = b1.penerbit_buku
            AND b1.id_buku < b2.id_buku
ORDER BY b1.penerbit_buku, b1.id_buku, b2.id_buku;


-- =====================================================================
-- BUKTI UNTUK LAPORAN: perbedaan INNER JOIN vs LEFT JOIN pada data proyek
-- =====================================================================

-- (a) Anggota yang punya peminjaman (INNER JOIN) -> anggota tanpa peminjaman ikut hilang
SELECT COUNT(DISTINCT a.nomor_anggota) AS anggota_inner_join
FROM anggota a
JOIN peminjaman p ON p.nomor_anggota = a.nomor_anggota;

-- (b) Semua anggota (LEFT JOIN) -> yang tidak punya peminjaman tetap terhitung
SELECT COUNT(DISTINCT a.nomor_anggota) AS anggota_left_join
FROM anggota a
LEFT JOIN peminjaman p ON p.nomor_anggota = a.nomor_anggota;

-- (c) Eksemplar yang pernah dipinjam vs seluruh eksemplar
SELECT (SELECT COUNT(DISTINCT d.id_eksemplar) FROM detail_peminjaman d) AS eksemplar_pernah_dipinjam,
       (SELECT COUNT(*) FROM eksemplar)                                  AS seluruh_eksemplar;


-- =====================================================================
-- BUKTI UNTUK LAPORAN: perkalian Kartesius pada data proyek
-- =====================================================================

-- (d) JOIN tanpa syarat: hasilnya = jumlah baris peminjaman x jumlah baris detail_peminjaman
SELECT COUNT(*) AS baris_kartesius FROM peminjaman, detail_peminjaman;

-- (e) Pembanding: jumlah baris masing-masing tabel dan hasil kalinya
SELECT (SELECT COUNT(*) FROM peminjaman)        AS baris_peminjaman,
       (SELECT COUNT(*) FROM detail_peminjaman) AS baris_detail,
       (SELECT COUNT(*) FROM peminjaman) * (SELECT COUNT(*) FROM detail_peminjaman) AS hasil_kali;

-- (f) JOIN dengan syarat ON yang benar: hasilnya sama dengan jumlah baris detail_peminjaman
SELECT COUNT(*) AS baris_join_benar
FROM peminjaman p
JOIN detail_peminjaman d ON d.id_peminjaman = p.id_peminjaman;

-- (Simpan berkas ini sebagai p10_join_perpus_016.sql, lalu commit dengan pesan "p10: join perpus")
