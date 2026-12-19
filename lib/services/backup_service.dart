import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/repositories/inventory_repository.dart';
import '../models/part.dart';
import '../models/stock_movement.dart';

class BackupService {
  BackupService(this._repository);

  final InventoryRepository _repository;

  Future<void> exportAndShare({required bool asCsv}) async {
    final data = await _repository.exportData();
    final extension = asCsv ? 'csv' : 'json';
    final contents = asCsv ? _encodeCsv(data) : const JsonEncoder.withIndent('  ').convert(data);
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      p.join(
        directory.path,
        'vertexstock-backup-${DateTime.now().millisecondsSinceEpoch}.$extension',
      ),
    );
    await file.writeAsString(contents, flush: true);
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'VertexStock Auto $extension backup',
    );
  }

  Future<bool> chooseAndImport() async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'csv'],
      withData: false,
    );
    if (selection == null) return false;
    final path = selection.files.single.path;
    if (path == null) throw const FormatException('Selected file has no local path.');
    final contents = await File(path).readAsString();
    final extension = p.extension(path).toLowerCase();
    final records = switch (extension) {
      '.json' => _decodeJson(contents),
      '.csv' => _decodeCsv(contents),
      _ => throw const FormatException('Choose a JSON or CSV backup file.'),
    };
    await _repository.importData(
      parts: records.parts,
      movements: records.movements,
    );
    return true;
  }

  _BackupRecords _decodeJson(String contents) {
    final decoded = jsonDecode(contents);
    if (decoded is! Map<String, dynamic> || decoded['format_version'] != 1) {
      throw const FormatException('Unsupported backup format.');
    }
    final partRecords = decoded['parts'];
    final movementRecords = decoded['movements'];
    if (partRecords is! List || movementRecords is! List) {
      throw const FormatException('Backup is missing inventory or movement data.');
    }
    return _BackupRecords(
      partRecords
          .map((record) => Part.fromMap(_mapRecord(record)))
          .toList(growable: false),
      movementRecords
          .map((record) => StockMovement.fromMap(_mapRecord(record)))
          .toList(growable: false),
    );
  }

  String _encodeCsv(Map<String, Object?> data) {
    final headers = ['record_type', ..._recordFields];
    final rows = <List<String>>[headers];
    for (final record in data['parts']! as List<Map<String, Object?>>) {
      rows.add(_row('part', record));
    }
    for (final record in data['movements']! as List<Map<String, Object?>>) {
      rows.add(_row('movement', record));
    }
    return rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
  }

  _BackupRecords _decodeCsv(String contents) {
    final rows = _parseCsv(contents);
    if (rows.isEmpty || rows.first.isEmpty || rows.first.first != 'record_type') {
      throw const FormatException('CSV backup header is invalid.');
    }
    final headers = rows.first;
    if (!_recordFields.every(headers.contains)) {
      throw const FormatException('CSV backup is missing required columns.');
    }
    final parts = <Part>[];
    final movements = <StockMovement>[];
    for (final row in rows.skip(1)) {
      if (row.every((value) => value.isEmpty)) continue;
      final values = <String, Object?>{};
      for (var index = 0; index < headers.length; index++) {
        values[headers[index]] = index < row.length ? row[index] : '';
      }
      final type = values.remove('record_type');
      if (type == 'part') {
        parts.add(Part.fromMap(values));
      } else if (type == 'movement') {
        movements.add(StockMovement.fromMap(values));
      } else {
        throw FormatException('Unknown CSV record type: $type');
      }
    }
    return _BackupRecords(parts, movements);
  }

  static const List<String> _recordFields = [
    'id',
    'name',
    'category',
    'car_brand',
    'car_model',
    'year_range',
    'oem_code',
    'vin_notes',
    'storage_zone',
    'condition',
    'status',
    'photos',
    'created_at',
    'updated_at',
    'part_id',
    'action',
    'previous_status',
    'new_status',
    'technician_name',
    'note',
    'previous_location',
    'new_location',
    'occurred_at',
  ];

  List<String> _row(String type, Map<String, Object?> record) => [
        type,
        ..._recordFields.map((field) {
          final value = record[field];
          if (field == 'photos' && value is List<String>) {
            return jsonEncode(value);
          }
          return value?.toString() ?? '';
        }),
      ];

  String _escapeCsv(String value) {
    if (!value.contains(',') &&
        !value.contains('"') &&
        !value.contains('\n') &&
        !value.contains('\r')) {
      return value;
    }
    return '"${value.replaceAll('"', '""')}"';
  }

  List<List<String>> _parseCsv(String input) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var index = 0; index < input.length; index++) {
      final character = input[index];
      if (quoted) {
        if (character == '"' && index + 1 < input.length && input[index + 1] == '"') {
          field.write('"');
          index++;
        } else if (character == '"') {
          quoted = false;
        } else {
          field.write(character);
        }
      } else if (character == '"' && field.isEmpty) {
        quoted = true;
      } else if (character == ',') {
        row.add(field.toString());
        field.clear();
      } else if (character == '\n' || character == '\r') {
        row.add(field.toString());
        field.clear();
        rows.add(row);
        row = <String>[];
        if (character == '\r' && index + 1 < input.length && input[index + 1] == '\n') {
          index++;
        }
      } else {
        field.write(character);
      }
    }
    if (quoted) throw const FormatException('CSV contains an unclosed quoted field.');
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  Map<String, Object?> _mapRecord(dynamic record) {
    if (record is! Map) throw const FormatException('Backup record is invalid.');
    return Map<String, Object?>.from(record);
  }
}

class _BackupRecords {
  const _BackupRecords(this.parts, this.movements);

  final List<Part> parts;
  final List<StockMovement> movements;
}
