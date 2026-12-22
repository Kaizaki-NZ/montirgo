import 'package:latlong2/latlong.dart';

import '../core/estimasi.dart';
import 'service_package.dart';
import 'vehicle.dart';

/// Isian form Pesan Derek (layar 7) yang siap dikirim.
class PermintaanDerek {
  const PermintaanDerek({
    required this.jemput,
    required this.tujuan,
    required this.paket,
    required this.estimasi,
    this.alamatJemput,
    this.alamatTujuan,
    this.kendaraan,
    this.asalOrderId,
  });

  final LatLng jemput;
  final String? alamatJemput;
  final LatLng tujuan;
  final String? alamatTujuan;

  /// Kendaraan dari Garasi; null bila memakai "Kendaraan lain".
  final Vehicle? kendaraan;
  final ServicePackage paket;
  final EstimasiDerek estimasi;

  /// Order montir yang berlanjut ke derek ini (eskalasi).
  final String? asalOrderId;
}
