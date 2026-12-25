USE perpus_016;

-- ---------- PERAN PETUGAS ----------
-- Kontak anggota untuk layanan sirkulasi (tanpa alamat,
-- jenis kelamin, dan tanggal daftar)
CREATE OR REPLACE VIEW v_petugas_anggota AS
  SELECT nomor_anggota, nama_anggota, no_hp_anggota, status_anggota
  FROM anggota;

-- Buku yang masih dipinjam
CREATE OR REPLACE VIEW v_petugas_pinjaman_aktif AS
  SELECT p.id_peminjaman, a.nomor_anggota, a.nama_anggota,
         e.kode_eksemplar, b.judul_buku,
         p.tanggal_pinjam, p.tanggal_jatuh_tempo
  FROM peminjaman p
  JOIN anggota a           ON a.nomor_anggota = p.nomor_anggota
  JOIN detail_peminjaman d ON d.id_peminjaman = p.id_peminjaman
  JOIN eksemplar e         ON e.id_eksemplar = d.id_eksemplar
  JOIN buku b              ON b.id_buku = e.id_buku
  WHERE d.status_detail = 'Dipinjam';

-- Eksemplar tersedia, petugas boleh memperbarui lewat view ini
CREATE OR REPLACE VIEW v_petugas_eksemplar_tersedia AS
  SELECT id_eksemplar, id_buku, kode_eksemplar,
         kondisi_eksemplar, status_eksemplar, lokasi_eksemplar
  FROM eksemplar
  WHERE status_eksemplar = 'Tersedia'
  WITH CHECK OPTION;

-- ---------- PERAN KEPALA PERPUSTAKAAN ----------
-- Rekap tanpa data pribadi
CREATE OR REPLACE VIEW v_kepala_rekap_peminjaman AS
  SELECT p.tanggal_pinjam,
         COUNT(DISTINCT p.id_peminjaman) AS jumlah_transaksi,
         COUNT(d.id_eksemplar)           AS jumlah_eksemplar
  FROM peminjaman p
  LEFT JOIN detail_peminjaman d ON d.id_peminjaman = p.id_peminjaman
  GROUP BY p.tanggal_pinjam;

CREATE OR REPLACE VIEW v_kepala_rekap_denda AS
  SELECT status_bayar,
         COUNT(*)           AS jumlah_denda,
         SUM(nominal_denda) AS total_denda
  FROM denda
  GROUP BY status_bayar;

-- ---------- PERAN ANGGOTA ----------
-- Katalog buku dan jumlah eksemplar tersedia
CREATE OR REPLACE VIEW v_anggota_katalog AS
  SELECT b.id_buku, b.isbn_buku, b.judul_buku, b.penulis_buku,
         b.penerbit_buku, b.tahun_terbit_buku, b.kategori_buku,
         COUNT(e.id_eksemplar) AS jumlah_tersedia
  FROM buku b
  LEFT JOIN eksemplar e
         ON e.id_buku = b.id_buku AND e.status_eksemplar = 'Tersedia'
  GROUP BY b.id_buku, b.isbn_buku, b.judul_buku, b.penulis_buku,
           b.penerbit_buku, b.tahun_terbit_buku, b.kategori_buku;
