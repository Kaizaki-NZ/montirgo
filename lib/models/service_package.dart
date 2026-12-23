import 'vehicle.dart';

/// Jenis layanan, sama dengan enum service_type di database.
enum ServiceType {
  emergency('Darurat'),
  routine('Servis Berkala'),
  towing('Derek');

  const ServiceType(this.label);

  final String label;

  static ServiceType dari(String nilai) => ServiceType.values.byName(nilai);
}

/// "Ganti oli (motor)" → "Ganti oli".
String tanpaJenisKendaraan(String nama) =>
    nama.replaceFirst(RegExp(r'\s*\((motor|mobil)\)$'), '');

/// Satu paket di service_catalog: dasar estimasi biaya. Tarif ditetapkan
/// platform, mitra tidak bisa mengubahnya.
class ServicePackage {
  const ServicePackage({
    required this.id,
    required this.serviceType,
    required this.vehicleType,
    required this.name,
    required this.basePrice,
    required this.pricePerKm,
    this.description,
    this.isLight = true,
    this.intervalKm,
  });

  final String id;
  final ServiceType serviceType;
  final VehicleType vehicleType;

  /// Nama di katalog, mis. "Ban bocor (motor)".
  final String name;
  final String? description;
  final int basePrice;
  final int pricePerKm;

  /// Layanan ringan: boleh dikerjakan mitra yang masih masa percobaan.
  final bool isLight;

  /// Jarak antar servis untuk Pengingat Servis. Null = tanpa pengingat.
  final int? intervalKm;

  /// Nama tanpa keterangan jenis kendaraan di akhir, untuk chip kendala:
  /// "Ban bocor (motor)" → "Ban bocor".
  String get namaKendala => tanpaJenisKendaraan(name);

  factory ServicePackage.fromMap(Map<String, dynamic> map) {
    return ServicePackage(
      id: map['id'] as String,
      serviceType: ServiceType.dari(map['service_type'] as String),
      vehicleType: VehicleType.dari(map['vehicle_type'] as String),
      name: map['name'] as String,
      description: map['description'] as String?,
      basePrice: map['base_price'] as int,
      pricePerKm: map['price_per_km'] as int,
      isLight: (map['is_light'] as bool?) ?? false,
      intervalKm: map['interval_km'] as int?,
    );
  }
}
