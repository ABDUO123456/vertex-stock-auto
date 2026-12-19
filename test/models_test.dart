import 'package:flutter_test/flutter_test.dart';
import 'package:vertexstock_auto/models/part.dart';
import 'package:vertexstock_auto/models/stock_movement.dart';

void main() {
  test('part fields and local photo paths survive database-map conversion', () {
    final createdAt = DateTime.utc(2025, 2, 14, 9);
    final part = Part(
      id: 'part-test-1',
      name: 'Alternator',
      category: 'Engine electrical',
      carBrand: 'Volvo',
      carModel: 'V60',
      yearRange: '2018-2021',
      oemCode: 'OEM-123',
      vinNotes: 'VIN suffix 7',
      storageZone: 'Rack A2',
      condition: PartCondition.tested,
      status: PartStatus.reserved,
      photos: const ['/local/photos/alternator.jpg'],
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    expect(part.toMap()['status'], 'reserved');
    expect(part.toMap()['condition'], 'tested');
    expect(part.toJson()['photos'], part.photos);
    final restored = Part.fromMap(part.toMap());

    expect(restored.id, part.id);
    expect(restored.name, part.name);
    expect(restored.carBrand, part.carBrand);
    expect(restored.oemCode, part.oemCode);
    expect(restored.status, PartStatus.reserved);
    expect(restored.condition, PartCondition.tested);
    expect(restored.photos, part.photos);
    expect(restored.createdAt, createdAt);
  });

  test('movement map retains status, location, technician, and timestamp', () {
    final occurredAt = DateTime.utc(2025, 2, 14, 10);
    final movement = StockMovement(
      id: 'movement-test-1',
      partId: 'part-test-1',
      action: MovementAction.locationTransfer,
      previousStatus: PartStatus.inStock,
      newStatus: PartStatus.inStock,
      technicianName: 'Alex',
      note: 'Moved to covered storage',
      previousLocation: 'Rack A2',
      newLocation: 'Bin 3',
      occurredAt: occurredAt,
    );

    expect(movement.toMap()['action'], 'location_transfer');
    expect(movement.toMap()['previous_status'], 'in_stock');
    final restored = StockMovement.fromMap(movement.toMap());

    expect(restored.action, MovementAction.locationTransfer);
    expect(restored.previousStatus, PartStatus.inStock);
    expect(restored.newStatus, PartStatus.inStock);
    expect(restored.technicianName, 'Alex');
    expect(restored.note, 'Moved to covered storage');
    expect(restored.previousLocation, 'Rack A2');
    expect(restored.newLocation, 'Bin 3');
    expect(restored.occurredAt, occurredAt);
  });

  test('initial check-in movement accepts the absent previous status', () {
    final movement = StockMovement(
      id: 'movement-test-2',
      partId: 'part-test-2',
      action: MovementAction.initialCheckIn,
      previousStatus: null,
      newStatus: PartStatus.inStock,
      technicianName: 'Alex',
      note: '',
      previousLocation: '',
      newLocation: 'Engine Bay',
      occurredAt: DateTime.utc(2025, 2, 14),
    );

    expect(StockMovement.fromMap(movement.toMap()).previousStatus, isNull);
  });
}
