import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/produk_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('asa_persewaan.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      // --- UPDATE VERSI KE 7 (Fitur Akumulasi Tanggal) ---
      version: 7,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. Tabel Pelanggan
    await db.execute('''
    CREATE TABLE pelanggan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama TEXT,
      nik TEXT,
      no_hp TEXT,
      nama_usaha TEXT,
      alamat TEXT,
      kota TEXT,
      kecamatan TEXT,
      link_lokasi TEXT,
      image_path TEXT,
      foto_ktp TEXT -- Tambahan kolom foto_ktp jika belum ada
    )
    ''');

    // 2. Tabel Produk
    await _createTableProduk(db);

    // 3. Tabel Transaksi (Versi Baru ada tanggal_akhir & bukti_foto)
    await db.execute('''
      CREATE TABLE transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_pelanggan TEXT,
        nama_produk TEXT,
        jenis_sewa TEXT,
        tanggal_mulai TEXT,
        tanggal_akhir TEXT, -- KOLOM BARU (Jatuh Tempo)
        harga_sewa REAL,
        biaya_ongkir REAL,
        total_biaya REAL,
        status TEXT,
        bukti_foto TEXT -- KOLOM BARU (Untuk Foto Bukti Dukung)
      )
    ''');

    // 4. Tabel Riwayat Perpanjang
    await _createTablePerpanjang(db);
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Migrasi Versi Lama
    if (oldVersion < 2) await _createTableProduk(db);

    if (oldVersion < 3) {
      try {
        await db.execute(
          "ALTER TABLE products ADD COLUMN weekly_price REAL DEFAULT 0",
        );
        await db.execute(
          "ALTER TABLE products ADD COLUMN monthly_price REAL DEFAULT 0",
        );
      } catch (e) {
        print("Kolom harga mungkin sudah ada: $e");
      }
    }

    if (oldVersion < 4) await _createTableTransaksi(db);

    if (oldVersion < 6) await _createTablePerpanjang(db);

    // --- UPGRADE KE VERSI 7 (Tambah Kolom tanggal_akhir & foto_ktp) ---
    if (oldVersion < 7) {
      try {
        // Tambah kolom tanggal_akhir di transaksi
        await db.execute("ALTER TABLE transaksi ADD COLUMN tanggal_akhir TEXT");
        // Tambah kolom bukti_foto di transaksi (jika belum ada)
        await db.execute("ALTER TABLE transaksi ADD COLUMN bukti_foto TEXT");
        // Tambah kolom foto_ktp di pelanggan (jika belum ada)
        await db.execute("ALTER TABLE pelanggan ADD COLUMN foto_ktp TEXT");
      } catch (e) {
        print("Gagal update tabel v7 (mungkin kolom sudah ada): $e");
      }
    }
  }

  // --- DEFINISI TABEL ---

  Future _createTableProduk(Database db) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        type TEXT,
        serial_number TEXT,
        purchase_date TEXT,
        purchase_price REAL,
        weekly_price REAL,
        monthly_price REAL,
        photo_path TEXT,
        status INTEGER
      )
    ''');
  }

  Future _createTableTransaksi(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_pelanggan TEXT,
        nama_produk TEXT,
        jenis_sewa TEXT,
        tanggal_mulai TEXT,
        tanggal_akhir TEXT,
        harga_sewa REAL,
        biaya_ongkir REAL,
        total_biaya REAL,
        status TEXT,
        bukti_foto TEXT
      )
    ''');
  }

  Future _createTablePerpanjang(Database db) async {
    await db.execute('''
      CREATE TABLE riwayat_perpanjang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        id_transaksi INTEGER,
        tgl_bayar TEXT,
        nominal REAL,
        keterangan TEXT
      )
    ''');
  }

  // ==========================================
  // 1. BAGIAN PELANGGAN
  // ==========================================

  Future<int> insertPelanggan(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('pelanggan', row);
  }

  Future<List<Map<String, dynamic>>> getAllPelanggan() async {
    final db = await instance.database;
    return await db.query('pelanggan', orderBy: 'id DESC');
  }

  Future<int> updatePelanggan(Map<String, dynamic> row) async {
    final db = await instance.database;
    int id = row['id'];
    return await db.update('pelanggan', row, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deletePelanggan(int id) async {
    final db = await instance.database;
    return await db.delete('pelanggan', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // 2. BAGIAN PRODUK
  // ==========================================

  Future<int> insertProduct(Product product) async {
    final db = await instance.database;
    return await db.insert('products', product.toMap());
  }

  Future<List<Product>> getProducts() async {
    final db = await instance.database;
    final result = await db.query('products', orderBy: 'id DESC');
    return result.map((json) => Product.fromMap(json)).toList();
  }

  Future<List<Map<String, dynamic>>> getAvailableProducts() async {
    final db = await instance.database;
    return await db.query('products', where: 'status = 1');
  }

  Future<List<String>> getProductTypes() async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT DISTINCT type FROM products ORDER BY type ASC',
    );
    return result.map((row) => row['type'] as String).toList();
  }

  Future<int> updateProduct(Product product) async {
    final db = await instance.database;
    return await db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await instance.database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // 3. BAGIAN TRANSAKSI
  // ==========================================

  Future<int> buatTransaksi(
    Map<String, dynamic> rowTransaksi,
    int idProduk,
  ) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      int idTrans = await txn.insert('transaksi', rowTransaksi);
      await txn.rawUpdate('UPDATE products SET status = 0 WHERE id = ?', [
        idProduk,
      ]);
      return idTrans;
    });
  }

  Future<List<Map<String, dynamic>>> getAllTransaksi() async {
    final db = await instance.database;
    return await db.query('transaksi', orderBy: 'id DESC');
  }

  Future<int> hapusTransaksi(int idTransaksi, String namaProduk) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      int result = await txn.delete(
        'transaksi',
        where: 'id = ?',
        whereArgs: [idTransaksi],
      );
      await txn.rawUpdate('UPDATE products SET status = 1 WHERE name = ?', [
        namaProduk,
      ]);
      return result;
    });
  }

  Future<void> updateStatusTransaksi(
    int idTransaksi,
    String statusBaru,
    String namaProduk,
  ) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.rawUpdate('UPDATE transaksi SET status = ? WHERE id = ?', [
        statusBaru,
        idTransaksi,
      ]);
      int statusProduk = (statusBaru == 'Berjalan') ? 0 : 1;
      await txn.rawUpdate('UPDATE products SET status = ? WHERE name = ?', [
        statusProduk,
        namaProduk,
      ]);
    });
  }

  Future<int> updateTransaksi(Map<String, dynamic> row) async {
    final db = await instance.database;
    int id = row['id'];
    return await db.transaction((txn) async {
      int result = await txn.update(
        'transaksi',
        row,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (row.containsKey('nama_produk') && row.containsKey('status')) {
        String status = row['status'];
        String namaProduk = row['nama_produk'];
        int statusProduk = (status == 'Berjalan') ? 0 : 1;
        await txn.rawUpdate('UPDATE products SET status = ? WHERE name = ?', [
          statusProduk,
          namaProduk,
        ]);
      }
      return result;
    });
  }

  // --- UPDATE BUKTI FOTO TRANSAKSI (BARU) ---
  Future<int> updateBuktiTransaksi(int id, String pathFoto) async {
    final db = await instance.database;
    return await db.rawUpdate(
      'UPDATE transaksi SET bukti_foto = ? WHERE id = ?',
      [pathFoto, id],
    );
  }

  // ==========================================
  // 4. BAGIAN PERPANJANG
  // ==========================================

  Future<void> prosesPerpanjangan(
    Map<String, dynamic> dataPerpanjang,
    int idTransaksi,
    String tanggalAkhirBaru,
  ) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.insert('riwayat_perpanjang', dataPerpanjang);
      await txn.rawUpdate(
        'UPDATE transaksi SET tanggal_akhir = ? WHERE id = ?',
        [tanggalAkhirBaru, idTransaksi],
      );
    });
  }

  Future<int> insertPerpanjang(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('riwayat_perpanjang', row);
  }

  Future<List<Map<String, dynamic>>> getTransaksiBerjalan() async {
    final db = await instance.database;
    return await db.query(
      'transaksi',
      where: "status = 'Berjalan' ORDER BY id DESC",
    );
  }

  Future<List<Map<String, dynamic>>> getAllPerpanjang() async {
    final db = await instance.database;
    return await db.rawQuery('''
      SELECT p.id, p.tgl_bayar, p.nominal, p.keterangan, t.nama_pelanggan, t.nama_produk 
      FROM riwayat_perpanjang p
      JOIN transaksi t ON p.id_transaksi = t.id
      ORDER BY p.id DESC
    ''');
  }

  // ==========================================
  // 5. FITUR UTILS (BACKUP & RESTORE)
  // ==========================================

  // Fungsi untuk menutup koneksi database sebelum restore
  Future<void> closeDB() async {
    final db = await instance.database;
    if (db.isOpen) {
      await db.close();
    }
  }
}
