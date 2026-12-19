import 'dart:convert';

enum PartStatus { inStock, reserved, checkedOut }

enum PartCondition { salvageOriginal, refurbished, tested }

extension PartStatusStorage on PartStatus {
  String get storageValue => switch (this) {
        PartStatus.inStock => 'in_stock',
        PartStatus.reserved => 'reserved',
        PartStatus.checkedOut => 'checked_out',
      };

  static PartStatus fromStorage(String value) => switch (value) {
        'in_stock' => PartStatus.inStock,
        'reserved' => PartStatus.reserved,
        'checked_out' => PartStatus.checkedOut,
        _ => throw ArgumentError.value(value, 'value', 'Unknown part status'),
      };
}

extension PartConditionStorage on PartCondition {
  String get storageValue => switch (this) {
        PartCondition.salvageOriginal => 'salvage_original',
        PartCondition.refurbished => 'refurbished',
        PartCondition.tested => 'tested',
      };

  static PartCondition fromStorage(String value) => switch (value) {
        'salvage_original' => PartCondition.salvageOriginal,
        'refurbished' => PartCondition.refurbished,
        'tested' => PartCondition.tested,
        _ => throw ArgumentError.value(value, 'value', 'Unknown part condition'),
      };
}

class Part {
  const Part({
    required this.id,
    required this.name,
    required this.category,
    required this.carBrand,
    required this.carModel,
    required this.yearRange,
    required this.oemCode,
    required this.vinNotes,
    required this.storageZone,
    required this.condition,
    required this.status,
    required this.photos,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String category;
  final String carBrand;
  final String carModel;
  final String yearRange;
  final String oemCode;
  final String vinNotes;
  final String storageZone;
  final PartCondition condition;
  final PartStatus status;
  final List<String> photos;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'car_brand': carBrand,
        'car_model': carModel,
        'year_range': yearRange,
        'oem_code': oemCode,
        'vin_notes': vinNotes,
        'storage_zone': storageZone,
        'condition': condition.storageValue,
        'status': status.storageValue,
        'photos': jsonEncode(photos),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Map<String, Object?> toJson() => {
        ...toMap(),
        'photos': photos,
      };

  factory Part.fromMap(Map<String, Object?> map) {
    final photoValue = map['photos'];
    final decodedPhotos = photoValue is String
        ? jsonDecode(photoValue) as List<dynamic>
        : photoValue as List<dynamic>? ?? const [];
    return Part(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      carBrand: map['car_brand'] as String,
      carModel: map['car_model'] as String,
      yearRange: map['year_range'] as String,
      oemCode: map['oem_code'] as String,
      vinNotes: map['vin_notes'] as String,
      storageZone: map['storage_zone'] as String,
      condition: PartConditionStorage.fromStorage(map['condition'] as String),
      status: PartStatusStorage.fromStorage(map['status'] as String),
      photos: decodedPhotos.cast<String>(),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Part copyWith({
    String? name,
    String? category,
    String? carBrand,
    String? carModel,
    String? yearRange,
    String? oemCode,
    String? vinNotes,
    String? storageZone,
    PartCondition? condition,
    PartStatus? status,
    List<String>? photos,
    DateTime? updatedAt,
  }) =>
      Part(
        id: id,
        name: name ?? this.name,
        category: category ?? this.category,
        carBrand: carBrand ?? this.carBrand,
        carModel: carModel ?? this.carModel,
        yearRange: yearRange ?? this.yearRange,
        oemCode: oemCode ?? this.oemCode,
        vinNotes: vinNotes ?? this.vinNotes,
        storageZone: storageZone ?? this.storageZone,
        condition: condition ?? this.condition,
        status: status ?? this.status,
        photos: photos ?? this.photos,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
