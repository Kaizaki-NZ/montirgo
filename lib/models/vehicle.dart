import 'catatan_servis.dart';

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
    this.freeServiceTotal,
    this.freeServiceUsed = 0,
    this.freeServiceMaxKm,
    this.odometerTerakhir,
    this.catatanServis = const [],
  });

  final String id;
  final VehicleType type;
  final String brand;
  final String model;
  final String plateNumber;
  final int? year;
  final bool isPrimary;

  /// Jatah servis gratis dari dealer. null = kendaraan tidak punya jatah.
  final int? freeServiceTotal;
  final int freeServiceUsed;
  final int? freeServiceMaxKm;

  /// Odometer servis terakhir (km), dari pesanan dan servis dealer selesai
  /// serta km yang diisi pelanggan.
  /// null = belum pernah dicatat.
  final int? odometerTerakhir;

  /// Servis terakhir per paket, dasar Pengingat Servis.
  final List<CatatanServis> catatanServis;

  /// "Honda Beat".
  String get nama => '$brand $model';

  /// Pengingat dengan target km paling dekat. Null bila belum ada catatan.
  CatatanServis? get pengingatTerdekat => catatanServis.isEmpty
      ? null
      : catatanServis.reduce((a, b) => b.targetKm < a.targetKm ? b : a);

  bool get punyaJatahGratis => freeServiceTotal != null;

  /// Sisa jatah servis gratis (0 bila habis atau tidak punya jatah).
  int get sisaServisGratis {
    final total = freeServiceTotal;
    if (total == null) return 0;
    final sisa = total - freeServiceUsed;
    return sisa < 0 ? 0 : sisa;
  }

  /// Masih ada jatah, tetapi odometernya sudah melewati batas km dealer.
  /// Tepat di batas masih boleh (sama dengan RPC create_dealer_booking).
  bool get jatahLewatBatasKm {
    final batas = freeServiceMaxKm, km = odometerTerakhir;
    return sisaServisGratis > 0 && batas != null && km != null && km > batas;
  }

  /// Jatah servis gratis bisa dipakai sekarang.
  bool get bisaServisGratis => sisaServisGratis > 0 && !jatahLewatBatasKm;

  /// [odometerTerakhir] dan [catatanServis] tidak ada di tabel vehicles, jadi
  /// diberikan terpisah.
  factory Vehicle.fromMap(
    Map<String, dynamic> map, {
    int? odometerTerakhir,
    List<CatatanServis> catatanServis = const [],
  }) {
    return Vehicle(
      id: map['id'] as String,
      type: VehicleType.dari(map['type'] as String),
      brand: map['brand'] as String,
      model: map['model'] as String,
      plateNumber: map['plate_number'] as String,
      year: map['year'] as int?,
      isPrimary: (map['is_primary'] as bool?) ?? false,
      freeServiceTotal: map['free_service_total'] as int?,
      freeServiceUsed: (map['free_service_used'] as int?) ?? 0,
      freeServiceMaxKm: map['free_service_max_km'] as int?,
      odometerTerakhir: odometerTerakhir,
      catatanServis: catatanServis,
    );
  }
}

/// Isian form Tambah/Ubah Kendaraan (layar 39), sebelum disimpan.
class DataKendaraan {
  const DataKendaraan({
    required this.type,
    required this.brand,
    required this.model,
    required this.plateNumber,
    this.year,
    this.isPrimary = false,
    this.freeServiceTotal,
    this.freeServiceUsed = 0,
    this.freeServiceMaxKm,
  });

  final VehicleType type;
  final String brand;
  final String model;
  final String plateNumber;
  final int? year;
  final bool isPrimary;
  final int? freeServiceTotal;
  final int freeServiceUsed;
  final int? freeServiceMaxKm;

  /// Kolom tabel vehicles. Switch jatah gratis mati = kolom dikosongkan
  /// (MASTER.md layar 39).
  Map<String, dynamic> keMap() => {
    'type': type.name,
    'brand': brand,
    'model': model,
    'plate_number': plateNumber,
    'year': year,
    'is_primary': isPrimary,
    'free_service_total': freeServiceTotal,
    'free_service_used': freeServiceUsed,
    'free_service_max_km': freeServiceMaxKm,
  };
}
