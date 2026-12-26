USE kopma_016;

-- ---------- PERSIAPAN ----------
SHOW CREATE TABLE barang;
-- Jika ck_barang_stok TIDAK ada, jalankan sekali:
-- ALTER TABLE barang ADD CONSTRAINT ck_barang_stok CHECK (stok_barang >= 0);

-- ---------- D.1a Jual 10 roti, stok tidak cukup: ROLLBACK ----------
SELECT kode_barang, stok_barang FROM barang WHERE kode_barang = 'MKN-001';

START TRANSACTION;
INSERT INTO penjualan (no_nota_penjualan, tgl_penjualan, id_petugas, id_anggota, bayar_penjualan)
VALUES ('PJ-2611-0900', '2026-11-01 09:00:00', 3, 4, 50000);
SET @id := LAST_INSERT_ID();
INSERT INTO detail_penjualan (id_penjualan, id_barang, qty_detail_penjualan, harga_satuan_detail_penjualan)
SELECT @id, id_barang, 10, harga_jual_barang FROM barang WHERE kode_barang = 'MKN-001';
UPDATE barang SET stok_barang = stok_barang - 10
WHERE kode_barang = 'MKN-001' AND stok_barang >= 10;
SELECT ROW_COUNT() AS baris_stok_berubah;   -- 0 = stok tidak cukup
ROLLBACK;

SELECT COUNT(*) AS jumlah_nota FROM penjualan WHERE no_nota_penjualan = 'PJ-2611-0900';
SELECT kode_barang, stok_barang FROM barang WHERE kode_barang = 'MKN-001';

-- ---------- D.1b Jual 2 roti: COMMIT ----------
START TRANSACTION;
INSERT INTO penjualan (no_nota_penjualan, tgl_penjualan, id_petugas, id_anggota, bayar_penjualan)
VALUES ('PJ-2611-0900', '2026-11-01 09:00:00', 3, 4, 50000);
SET @id := LAST_INSERT_ID();
INSERT INTO detail_penjualan (id_penjualan, id_barang, qty_detail_penjualan, harga_satuan_detail_penjualan)
SELECT @id, id_barang, 2, harga_jual_barang FROM barang WHERE kode_barang = 'MKN-001';
UPDATE barang SET stok_barang = stok_barang - 2
WHERE kode_barang = 'MKN-001' AND stok_barang >= 2;
SELECT ROW_COUNT() AS baris_stok_berubah;   -- harus 1
SELECT COUNT(*) AS jumlah_detail FROM detail_penjualan WHERE id_penjualan = @id;  -- minimal 1
COMMIT;

SELECT kode_barang, stok_barang FROM barang WHERE kode_barang = 'MKN-001';

-- ---------- D.2 Galat tidak menutup transaksi ----------
START TRANSACTION;
UPDATE barang SET stok_barang = stok_barang - 10 WHERE kode_barang = 'MKN-001';  -- HARUS error 3819
-- Pengganti @@in_transaction (hanya ada di MariaDB):
SELECT STATE FROM performance_schema.events_transactions_current
WHERE THREAD_ID = PS_CURRENT_THREAD_ID();   -- ACTIVE = masih terbuka
ROLLBACK;

-- ---------- D.3 Simulasi listrik padam ----------
SELECT * FROM penjualan WHERE no_nota_penjualan = 'PJ-2611-0901';

-- ---------- D.4a Commit implisit ----------
START TRANSACTION;
INSERT INTO penjualan (no_nota_penjualan, tgl_penjualan, id_petugas, id_anggota, bayar_penjualan)
VALUES ('PJ-2611-0902', '2026-11-01 11:00:00', 3, 4, 10000);
CREATE TABLE uji_commit (x INT);
ROLLBACK;
SELECT no_nota_penjualan FROM penjualan WHERE no_nota_penjualan = 'PJ-2611-0902';  -- tetap ada
DELETE FROM penjualan WHERE no_nota_penjualan = 'PJ-2611-0902';
DROP TABLE uji_commit;

-- ---------- D.4b SAVEPOINT ----------
SELECT stok_barang FROM barang WHERE kode_barang = 'ATK-001';
START TRANSACTION;
UPDATE barang SET stok_barang = stok_barang + 1 WHERE kode_barang = 'ATK-001';
SAVEPOINT sp_tambah_satu;
UPDATE barang SET stok_barang = stok_barang + 100 WHERE kode_barang = 'ATK-001';
ROLLBACK TO SAVEPOINT sp_tambah_satu;
COMMIT;
SELECT stok_barang FROM barang WHERE kode_barang = 'ATK-001';  -- bertambah 1

-- =============================================================
-- E.1 Penerimaan barang dari pemasok
-- Skenario 1: faktur berstatus 'dipesan' -> COMMIT
-- =============================================================
SELECT b.kode_barang, b.stok_barang, d.qty_detail_pembelian
FROM detail_pembelian d JOIN barang b ON b.id_barang = d.id_barang
WHERE d.id_pembelian = 26;

START TRANSACTION;
UPDATE pembelian SET status_pembelian = 'diterima'
WHERE id_pembelian = 26 AND status_pembelian = 'dipesan';
SET @status := ROW_COUNT();
UPDATE barang b JOIN detail_pembelian d ON d.id_barang = b.id_barang
SET b.stok_barang = b.stok_barang + d.qty_detail_pembelian
WHERE d.id_pembelian = 26 AND @status = 1;
SET @stok := ROW_COUNT();
SELECT @status AS status_berubah, @stok AS barang_ditambah,
       IF(@status = 1 AND @stok > 0, 'COMMIT', 'ROLLBACK') AS keputusan;
COMMIT;

-- Skenario 2: faktur yang sama diterima lagi -> ROLLBACK
START TRANSACTION;
UPDATE pembelian SET status_pembelian = 'diterima'
WHERE id_pembelian = 26 AND status_pembelian = 'dipesan';
SET @status := ROW_COUNT();
UPDATE barang b JOIN detail_pembelian d ON d.id_barang = b.id_barang
SET b.stok_barang = b.stok_barang + d.qty_detail_pembelian
WHERE d.id_pembelian = 26 AND @status = 1;
SET @stok := ROW_COUNT();
SELECT @status AS status_berubah, @stok AS barang_ditambah,
       IF(@status = 1 AND @stok > 0, 'COMMIT', 'ROLLBACK') AS keputusan;
ROLLBACK;

-- =============================================================
-- E.2 Batas item per nota = P + 2
-- =============================================================
SET @P := 8;   -- P = (16 mod 9) + 1 = 8, batas item = P + 2 = 10

-- Skenario 1: nota tiga barang
START TRANSACTION;
INSERT INTO penjualan (no_nota_penjualan, tgl_penjualan, id_petugas, id_anggota, bayar_penjualan)
VALUES ('PJ-2611-0903', '2026-11-01 13:00:00', 3, 1, 50000);
SET @id := LAST_INSERT_ID();
INSERT INTO detail_penjualan (id_penjualan, id_barang, qty_detail_penjualan, harga_satuan_detail_penjualan)
SELECT @id, id_barang, 1, harga_jual_barang FROM barang
WHERE kode_barang IN ('ATK-001', 'ATK-002', 'MNM-001');
UPDATE barang b JOIN detail_penjualan d ON d.id_barang = b.id_barang
SET b.stok_barang = b.stok_barang - d.qty_detail_penjualan
WHERE d.id_penjualan = @id AND b.stok_barang >= d.qty_detail_penjualan;
SET @stok := ROW_COUNT();
SELECT COUNT(*) INTO @n FROM detail_penjualan WHERE id_penjualan = @id;
SELECT @n AS jumlah_item, @P + 2 AS batas, @stok AS stok_berubah,
       CASE WHEN @P IS NULL THEN 'ROLLBACK, isi @P dulu'
            WHEN @n BETWEEN 1 AND @P + 2 AND @stok = @n THEN 'COMMIT'
            ELSE 'ROLLBACK' END AS keputusan;
COMMIT;   -- ketik ROLLBACK jika keputusan = ROLLBACK

-- Skenario 2: P + 3 barang (melebihi batas) -> ROLLBACK
START TRANSACTION;
INSERT INTO penjualan (no_nota_penjualan, tgl_penjualan, id_petugas, id_anggota, bayar_penjualan)
VALUES ('PJ-2611-0904', '2026-11-01 14:00:00', 3, 1, 200000);
SET @id := LAST_INSERT_ID();
INSERT INTO detail_penjualan (id_penjualan, id_barang, qty_detail_penjualan, harga_satuan_detail_penjualan)
SELECT @id, id_barang, 1, harga_jual_barang
FROM (SELECT id_barang, harga_jual_barang,
             ROW_NUMBER() OVER (ORDER BY id_barang) AS urutan
      FROM barang WHERE stok_barang > 0) AS t
WHERE urutan <= @P + 3;
UPDATE barang b JOIN detail_penjualan d ON d.id_barang = b.id_barang
SET b.stok_barang = b.stok_barang - d.qty_detail_penjualan
WHERE d.id_penjualan = @id AND b.stok_barang >= d.qty_detail_penjualan;
SET @stok := ROW_COUNT();
SELECT COUNT(*) INTO @n FROM detail_penjualan WHERE id_penjualan = @id;
SELECT @n AS jumlah_item, @P + 2 AS batas, @stok AS stok_berubah,
       CASE WHEN @P IS NULL THEN 'ROLLBACK, isi @P dulu'
            WHEN @n BETWEEN 1 AND @P + 2 AND @stok = @n THEN 'COMMIT'
            ELSE 'ROLLBACK' END AS keputusan;
ROLLBACK;

SELECT no_nota_penjualan FROM penjualan
WHERE no_nota_penjualan IN ('PJ-2611-0903', 'PJ-2611-0904');  -- hanya 0903
