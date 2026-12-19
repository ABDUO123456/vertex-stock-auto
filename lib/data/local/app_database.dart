import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Future<Database>? _databaseFuture;

  Future<Database> get database async {
    final existing = _databaseFuture;
    if (existing != null) return existing;

    final opening = _openDatabase();
    _databaseFuture = opening;
    try {
      return await opening;
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final directory = await getApplicationSupportDirectory();
    return openDatabase(
      p.join(directory.path, 'vertexstock_auto.db'),
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
    );
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE parts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        car_brand TEXT NOT NULL,
        car_model TEXT NOT NULL,
        year_range TEXT NOT NULL,
        oem_code TEXT NOT NULL,
        vin_notes TEXT NOT NULL,
        storage_zone TEXT NOT NULL,
        condition TEXT NOT NULL CHECK(condition IN ('salvage_original', 'refurbished', 'tested')),
        status TEXT NOT NULL CHECK(status IN ('in_stock', 'reserved', 'checked_out')),
        photos TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE stock_movements (
        id TEXT PRIMARY KEY,
        part_id TEXT NOT NULL REFERENCES parts(id) ON DELETE CASCADE,
        action TEXT NOT NULL,
        previous_status TEXT,
        new_status TEXT NOT NULL,
        technician_name TEXT NOT NULL,
        note TEXT NOT NULL,
        previous_location TEXT NOT NULL,
        new_location TEXT NOT NULL,
        occurred_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX parts_status_idx ON parts(status)');
    await db.execute('CREATE INDEX parts_oem_idx ON parts(oem_code)');
    await db.execute(
      'CREATE INDEX movements_part_time_idx ON stock_movements(part_id, occurred_at DESC)',
    );
  }
}
