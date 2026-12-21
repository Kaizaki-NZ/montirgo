/// Jenis kendaraan, sama dengan enum vehicle_type di database.
enum VehicleType {
  motor('Motor'),
  mobil('Mobil');

  const VehicleType(this.label);

  final String label;

  static VehicleType dari(String nilai) => VehicleType.values.byName(nilai);
}

/// Satu kendaraan di Garasi pelanggan (tabel vehicles).
class Vehicle {
  const Vehicle({
    required this.id,
    required this.type,
    required this.brand,
    required this.model,
    required this.plateNumber,
    this.year,
    this.isPrimary = false,
  });

  final String id;
  final VehicleType type;
  final String brand;
  final String model;
  final String plateNumber;
  final int? year;
  final bool isPrimary;

  /// "Honda Beat".
  String get nama => '$brand $model';

  factory Vehicle.fromMap(Map<String, dynamic> map) {
    return Vehicle(
      id: map['id'] as String,
      type: VehicleType.dari(map['type'] as String),
      brand: map['brand'] as String,
      model: map['model'] as String,
      plateNumber: map['plate_number'] as String,
      year: map['year'] as int?,
      isPrimary: (map['is_primary'] as bool?) ?? false,
    );
  }
}
