/// Rumus estimasi biaya (desain teknis bagian 4). Hanya estimasi: harga final
/// diisi mitra saat pekerjaan selesai.
library;

import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'constants.dart';
import 'geo.dart';

/// Pendapatan bersih mitra (90%) dari satu harga.
int pendapatanBersih(int harga) => harga - (harga * kPotonganAplikasi).round();

/// Biaya montir datang & mengecek kendaraan yang akhirnya diderek:
/// Rp25.000 + Rp3.000 per km (dibulatkan ke atas).
int biayaCekMontir(double? jarakKm) =>
    kBiayaDiagnosaDasar + kTarifDaruratPerKm * (jarakKm ?? 0).ceil();

/// Harga final tertinggi tanpa persetujuan pelanggan: 1,5 × estimasi, atau
/// estimasi + Rp50.000 bila itu lebih besar. Sama dengan price_limit di database.
int batasHargaFinal(int estimasi) =>
    math.max((estimasi * 1.5).ceil(), estimasi + 50000);

/// Servis Berkala: harga paket + biaya kunjungan tetap.
int estimasiServisBerkala(int hargaPaket) =>
    hargaPaket + kBiayaKunjunganServisBerkala;

/// Rincian estimasi Darurat untuk ditampilkan baris per baris.
class EstimasiDarurat {
  const EstimasiDarurat({
    required this.hargaPaket,
    required this.tarifPerKm,
    this.jarakKm,
  });

  final int hargaPaket;
  final int tarifPerKm;

  /// Estimasi jarak mitra terdekat ke pelanggan (sudah × faktor jalan).
  /// Null bila belum ada mitra online di sekitar.
  final double? jarakKm;

  /// Jarak dibulatkan ke atas ke km penuh (1,2 km → 2 km).
  int get kmDitagih => jarakKm == null ? 0 : jarakKm!.ceil();

  int get biayaJarak => kmDitagih * tarifPerKm;

  int get total => hargaPaket + biayaJarak;
}

/// Rincian estimasi Derek. Jarak jemput → tujuan ditagih per 0,1 km supaya
/// angka yang tampil ("3,1 km × Rp15.000") sama persis dengan hitungannya.
class EstimasiDerek {
  EstimasiDerek({
    required this.tarifDasar,
    required this.tarifPerKm,
    required double jarakKm,
  }) : jarakKm = (jarakKm * 10).round() / 10;

  /// Dari dua titik di peta (garis lurus × faktor jalan).
  EstimasiDerek.antara(
    LatLng dari,
    LatLng ke, {
    required int tarifDasar,
    required int tarifPerKm,
  }) : this(
         tarifDasar: tarifDasar,
         tarifPerKm: tarifPerKm,
         jarakKm: estimasiJarakJalanKm(
           dari.latitude,
           dari.longitude,
           ke.latitude,
           ke.longitude,
         ),
       );

  final int tarifDasar;
  final int tarifPerKm;
  final double jarakKm;

  int get biayaJarak => (jarakKm * tarifPerKm).round();

  int get total => tarifDasar + biayaJarak;
}
