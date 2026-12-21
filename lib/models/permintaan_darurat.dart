import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import '../core/estimasi.dart';
import 'service_package.dart';
import 'vehicle.dart';

/// Isian form Darurat (layar 4) yang siap dikirim. Disimpan utuh supaya
/// "Cari Lagi" di layar Tidak Ditemukan bisa memesan ulang tanpa mengisi lagi.
class PermintaanDarurat {
  const PermintaanDarurat({
    required this.lokasi,
    required this.jenisKendaraan,
    required this.paket,
    required this.estimasi,
    this.alamat,
    this.kendaraan,
    this.catatan,
    this.foto,
  });

  final LatLng lokasi;
  final String? alamat;

  /// Kendaraan dari Garasi; null bila memakai "Kendaraan lain".
  final Vehicle? kendaraan;
  final VehicleType jenisKendaraan;

  /// Paket kendala yang dipilih (menentukan harga dasar).
  final ServicePackage paket;
  final String? catatan;

  /// Foto kerusakan yang sudah dikompres (JPEG), opsional.
  final Uint8List? foto;
  final EstimasiDarurat estimasi;
}
