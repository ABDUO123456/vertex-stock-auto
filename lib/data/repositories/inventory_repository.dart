import 'package:sqflite/sqflite.dart';

import '../../models/part.dart';
import '../../models/stock_movement.dart';
import '../local/app_database.dart';

class InventoryRepository {
  InventoryRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<Part>> search({
    String query = '',
    PartStatus? status,
  }) async {
    final db = await _appDatabase.database;
    final clauses = <String>[];
    final arguments = <Object?>[];
    final normalizedQuery = query.trim();
    if (normalizedQuery.isNotEmpty) {
      clauses.add(
        '(name LIKE ? OR category LIKE ? OR car_brand LIKE ? OR car_model LIKE ? '
        'OR year_range LIKE ? OR oem_code LIKE ? OR vin_notes LIKE ? OR storage_zone LIKE ?)',
      );
      final pattern = '%$normalizedQuery%';
      arguments.addAll(List<Object?>.filled(8, pattern));
    }
    if (status != null) {
      clauses.add('status = ?');
      arguments.add(status.storageValue);
    }
    final rows = await db.query(
      'parts',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: arguments,
      orderBy: 'updated_at DESC, name COLLATE NOCASE ASC',
    );
    return rows.map(Part.fromMap).toList(growable: false);
  }

  Future<Part?> getPart(String id) async {
    final db = await _appDatabase.database;
    final rows = await db.query('parts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Part.fromMap(rows.first);
  }

  Future<List<StockMovement>> movementsFor(String partId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'stock_movements',
      where: 'part_id = ?',
      whereArgs: [partId],
      orderBy: 'occurred_at DESC',
    );
    return rows.map(StockMovement.fromMap).toList(growable: false);
  }

  Future<Map<PartStatus, int>> statusCounts() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT status, COUNT(*) AS quantity FROM parts GROUP BY status',
    );
    final counts = {for (final status in PartStatus.values) status: 0};
    for (final row in rows) {
      counts[PartStatusStorage.fromStorage(row['status'] as String)] =
          row['quantity'] as int;
    }
    return counts;
  }

  Future<void> createPart(Part part, {required String technicianName}) async {
    _requireTechnician(technicianName);
    if (part.status != PartStatus.inStock) {
      throw ArgumentError('New parts must start in stock.');
    }
    final db = await _appDatabase.database;
    await db.transaction((transaction) async {
      await transaction.insert('parts', part.toMap());
      await transaction.insert(
        'stock_movements',
        StockMovement(
          id: _newId(),
          partId: part.id,
          action: MovementAction.initialCheckIn,
          previousStatus: null,
          newStatus: part.status,
          technicianName: technicianName.trim(),
          note: '',
          previousLocation: '',
          newLocation: part.storageZone,
          occurredAt: part.createdAt,
        ).toMap(),
      );
    });
  }

  Future<void> updatePart(
    Part edited, {
    required String technicianName,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((transaction) async {
      final rows = await transaction.query(
        'parts',
        where: 'id = ?',
        whereArgs: [edited.id],
      );
      if (rows.isEmpty) throw StateError('Part not found: ${edited.id}');
      final current = Part.fromMap(rows.first);
      if (current.storageZone != edited.storageZone) {
        _requireTechnician(technicianName);
      }
      final updated = edited.copyWith(
        status: current.status,
        updatedAt: DateTime.now(),
      );
      await transaction.update(
        'parts',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );
      if (current.storageZone != updated.storageZone) {
        await transaction.insert(
          'stock_movements',
          StockMovement(
            id: _newId(),
            partId: updated.id,
            action: MovementAction.locationTransfer,
            previousStatus: current.status,
            newStatus: current.status,
            technicianName: technicianName.trim(),
            note: '',
            previousLocation: current.storageZone,
            newLocation: updated.storageZone,
            occurredAt: updated.updatedAt,
          ).toMap(),
        );
      }
    });
  }

  Future<void> transition({
    required String partId,
    required MovementAction action,
    required String technicianName,
    required String note,
    String? newLocation,
  }) async {
    _requireTechnician(technicianName);
    final db = await _appDatabase.database;
    await db.transaction((transaction) async {
      final rows = await transaction.query(
        'parts',
        where: 'id = ?',
        whereArgs: [partId],
      );
      if (rows.isEmpty) throw StateError('Part not found: $partId');
      final part = Part.fromMap(rows.first);
      var nextStatus = part.status;
      var nextLocation = part.storageZone;

      switch (action) {
        case MovementAction.reservation:
          if (part.status != PartStatus.inStock) {
            throw StateError('Only in-stock parts can be reserved.');
          }
          nextStatus = PartStatus.reserved;
          break;
        case MovementAction.checkOut:
          if (part.status != PartStatus.inStock &&
              part.status != PartStatus.reserved) {
            throw StateError('Only available or reserved parts can be checked out.');
          }
          nextStatus = PartStatus.checkedOut;
          break;
        case MovementAction.returnToStock:
          if (part.status != PartStatus.checkedOut &&
              part.status != PartStatus.reserved) {
            throw StateError('Only checked-out or reserved parts can be returned.');
          }
          nextStatus = PartStatus.inStock;
          break;
        case MovementAction.locationTransfer:
          final location = newLocation?.trim() ?? '';
          if (location.isEmpty) throw ArgumentError('New location is required.');
          if (location == part.storageZone) {
            throw ArgumentError('New location must be different.');
          }
          nextLocation = location;
          break;
        case MovementAction.initialCheckIn:
          throw ArgumentError('Initial check-in is only valid when creating a part.');
      }

      final now = DateTime.now();
      await transaction.update(
        'parts',
        {
          'status': nextStatus.storageValue,
          'storage_zone': nextLocation,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [partId],
      );
      await transaction.insert(
        'stock_movements',
        StockMovement(
          id: _newId(),
          partId: partId,
          action: action,
          previousStatus: part.status,
          newStatus: nextStatus,
          technicianName: technicianName.trim(),
          note: note.trim(),
          previousLocation: part.storageZone,
          newLocation: nextLocation,
          occurredAt: now,
        ).toMap(),
      );
    });
  }

  Future<Map<String, Object?>> exportData() async {
    final db = await _appDatabase.database;
    final partRows = await db.query('parts', orderBy: 'created_at ASC');
    final movementRows =
        await db.query('stock_movements', orderBy: 'occurred_at ASC');
    return {
      'format_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'parts': partRows
          .map(Part.fromMap)
          .map((part) => part.toJson())
          .toList(growable: false),
      'movements': movementRows
          .map(StockMovement.fromMap)
          .map((movement) => movement.toMap())
          .toList(growable: false),
    };
  }

  Future<void> importData({
    required List<Part> parts,
    required List<StockMovement> movements,
  }) async {
    final db = await _appDatabase.database;
    await db.transaction((transaction) async {
      await transaction.delete('stock_movements');
      await transaction.delete('parts');
      for (final part in parts) {
        await transaction.insert('parts', part.toMap());
      }
      for (final movement in movements) {
        await transaction.insert('stock_movements', movement.toMap());
      }
    });
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_idSequence++}';

  void _requireTechnician(String technicianName) {
    if (technicianName.trim().isEmpty) {
      throw ArgumentError('Technician name is required for stock audit records.');
    }
  }

  static int _idSequence = 0;
}
