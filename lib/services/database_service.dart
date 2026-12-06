import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService._internal();

  static final DatabaseService instance = DatabaseService._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'stoku.db');

    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE barang (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL,
        harga REAL NOT NULL,
        stok INTEGER NOT NULL,
        deskripsi TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'synced',
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_barang_user_id
      ON barang(user_id)
    ''');
  }

  Future<List<Map<String, dynamic>>> ambilBarangLokal(String userId) async {
    final db = await database;

    return db.query(
      'barang',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
  }

  Future<void> tambahBarangLokal(Map<String, dynamic> data) async {
    final db = await database;
    final sekarang = DateTime.now().toIso8601String();

    await db.insert('barang', {
      ...data,
      'created_at': data['created_at'] ?? sekarang,
      'updated_at': data['updated_at'] ?? sekarang,
      'sync_status': 'pending_insert',
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> simpanBarangDariServer(Map<String, dynamic> data) async {
    final db = await database;
    final sekarang = DateTime.now().toIso8601String();

    await db.insert('barang', {
      ...data,
      'created_at': data['created_at'] ?? sekarang,
      'updated_at': data['updated_at'] ?? sekarang,
      'sync_status': 'synced',
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> perbaruiCacheDariServer(
    String userId,
    List<Map<String, dynamic>> data,
  ) async {
    final db = await database;
    final sekarang = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      
      await txn.delete(
        'barang',
        where: "user_id = ? AND sync_status = 'synced'",
        whereArgs: [userId],
      );

      for (final item in data) {
        
        if (item['user_id']?.toString() != userId) {
          continue;
        }

        await txn.insert('barang', {
          ...item,
          'created_at': item['created_at'] ?? sekarang,
          'updated_at': item['updated_at'] ?? sekarang,
          'sync_status': 'synced',
          'is_deleted': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<void> editBarangLokal(String id, Map<String, dynamic> data) async {
    final db = await database;

    await db.transaction((txn) async {
      final hasil = await txn.query(
        'barang',
        columns: ['sync_status'],
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, data['user_id']],
        limit: 1,
      );

      if (hasil.isEmpty) {
        throw StateError('Barang yang akan diedit tidak ditemukan.');
      }

      final statusLama = hasil.first['sync_status'];

      final statusBaru = statusLama == 'pending_insert'
          ? 'pending_insert'
          : 'pending_update';

      final jumlahBerubah = await txn.update(
        'barang',
        {
          'nama': data['nama'],
          'kategori': data['kategori'],
          'harga': data['harga'],
          'stok': data['stok'],
          'deskripsi': data['deskripsi'],
          'updated_at': DateTime.now().toIso8601String(),
          'sync_status': statusBaru,
          'is_deleted': 0,
        },
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, data['user_id']],
      );

      if (jumlahBerubah == 0) {
        throw StateError('Gagal memperbarui data barang lokal.');
      }
    });
  }

  Future<void> hapusBarangLokal(String id) async {
    final db = await database;

    await db.transaction((txn) async {
      final hasil = await txn.query(
        'barang',
        columns: ['sync_status'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (hasil.isEmpty) return;

      final status = hasil.first['sync_status'];

      if (status == 'pending_insert') {
        await txn.delete('barang', where: 'id = ?', whereArgs: [id]);
        return;
      }

      if (status == 'pending_delete') return;

      await txn.update(
        'barang',
        {
          'is_deleted': 1,
          'sync_status': 'pending_delete',
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<List<Map<String, dynamic>>> ambilDataBelumSinkron() async {
    final db = await database;

    return db.query(
      'barang',
      where: "sync_status != 'synced'",
      orderBy: 'updated_at ASC',
    );
  }

  Future<void> tandaiSudahSinkron(String id) async {
    final db = await database;

    await db.update(
      'barang',
      {'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> hapusPermanenLokal(String id) async {
    final db = await database;

    await db.delete('barang', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
