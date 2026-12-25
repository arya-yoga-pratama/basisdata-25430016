USE kopma_016;

-- D.1 Langkah 1: view kasir (tanpa no HP dan tanggal daftar)
CREATE OR REPLACE VIEW v_kasir_anggota AS
  SELECT id_anggota, no_anggota, nim_anggota, nama_anggota, status_anggota
  FROM anggota;

-- D.1 Langkah 1: view gudang (hanya barang menipis)
CREATE OR REPLACE VIEW v_barang_menipis AS
  SELECT kode_barang, nama_barang, stok_barang, stok_min_barang
  FROM barang
  WHERE stok_barang < stok_min_barang
  WITH CHECK OPTION;

-- D.1 Langkah 2: view barang untuk kasir (tanpa stok minimum)
CREATE OR REPLACE VIEW v_kasir_barang AS
  SELECT kode_barang, nama_barang, harga_jual_barang, stok_barang
  FROM barang;

-- D.1 Langkah 2: view omzet untuk ketua (tanpa rincian nota)
CREATE OR REPLACE VIEW v_omzet_harian AS
  SELECT DATE(p.tgl_penjualan) AS tanggal,
         COUNT(DISTINCT p.id_penjualan) AS jumlah_nota,
         SUM(d.qty_detail_penjualan * d.harga_satuan_detail_penjualan) AS omzet
  FROM penjualan p
  JOIN detail_penjualan d ON d.id_penjualan = p.id_penjualan
  GROUP BY DATE(p.tgl_penjualan);

-- D.1 Langkah 3: periksa DEFINER
SHOW CREATE VIEW v_kasir_anggota;

-- D.4 Langkah 6: uji WITH CHECK OPTION (HARUS ditolak, ERROR 1369)
UPDATE v_barang_menipis
SET stok_barang = 50
WHERE nama_barang = 'Roti Cokelat';
