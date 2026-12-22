import 'package:latlong2/latlong.dart';

import 'mitra_terdekat.dart';
import 'service_package.dart';
import 'vehicle.dart';

/// Isian Servis Berkala (layar 40 + mitra dari layar 14) yang siap dikirim.
class PermintaanServis {
  const PermintaanServis({
    required this.lokasi,
    required this.kendaraan,
    required this.paket,
    required this.jadwal,
    required this.mitra,
    required this.estimasi,
    this.alamat,
  });

  final LatLng lokasi;
  final String? alamat;
  final Vehicle kendaraan;
  final ServicePackage paket;
  final DateTime jadwal;
  final MitraTerdekat mitra;

  /// Harga paket + biaya kunjungan.
  final int estimasi;
}
