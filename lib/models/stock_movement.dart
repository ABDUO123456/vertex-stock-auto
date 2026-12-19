import 'part.dart';

enum MovementAction {
  initialCheckIn,
  reservation,
  checkOut,
  returnToStock,
  locationTransfer,
}

extension MovementActionStorage on MovementAction {
  String get storageValue => switch (this) {
        MovementAction.initialCheckIn => 'initial_check_in',
        MovementAction.reservation => 'reservation',
        MovementAction.checkOut => 'check_out',
        MovementAction.returnToStock => 'return_to_stock',
        MovementAction.locationTransfer => 'location_transfer',
      };

  static MovementAction fromStorage(String value) => switch (value) {
        'initial_check_in' => MovementAction.initialCheckIn,
        'reservation' => MovementAction.reservation,
        'check_out' => MovementAction.checkOut,
        'return_to_stock' => MovementAction.returnToStock,
        'location_transfer' => MovementAction.locationTransfer,
        _ => throw ArgumentError.value(value, 'value', 'Unknown movement action'),
      };
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.partId,
    required this.action,
    required this.previousStatus,
    required this.newStatus,
    required this.technicianName,
    required this.note,
    required this.previousLocation,
    required this.newLocation,
    required this.occurredAt,
  });

  final String id;
  final String partId;
  final MovementAction action;
  final PartStatus? previousStatus;
  final PartStatus newStatus;
  final String technicianName;
  final String note;
  final String previousLocation;
  final String newLocation;
  final DateTime occurredAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'part_id': partId,
        'action': action.storageValue,
        'previous_status': previousStatus?.storageValue,
        'new_status': newStatus.storageValue,
        'technician_name': technicianName,
        'note': note,
        'previous_location': previousLocation,
        'new_location': newLocation,
        'occurred_at': occurredAt.toIso8601String(),
      };

  factory StockMovement.fromMap(Map<String, Object?> map) => StockMovement(
        id: map['id'] as String,
        partId: map['part_id'] as String,
        action: MovementActionStorage.fromStorage(map['action'] as String),
        previousStatus: map['previous_status'] == null ||
                map['previous_status'] == ''
            ? null
            : PartStatusStorage.fromStorage(map['previous_status'] as String),
        newStatus: PartStatusStorage.fromStorage(map['new_status'] as String),
        technicianName: map['technician_name'] as String,
        note: map['note'] as String,
        previousLocation: map['previous_location'] as String,
        newLocation: map['new_location'] as String,
        occurredAt: DateTime.parse(map['occurred_at'] as String),
      );
}
