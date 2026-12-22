/// Rumus estimasi biaya (desain teknis bagian 4). Hanya estimasi: harga final
/// diisi mitra saat pekerjaan selesai.
library;

import 'constants.dart';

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

  final int tarifDasar;
  final int tarifPerKm;
  final double jarakKm;

  int get biayaJarak => (jarakKm * tarifPerKm).round();

  int get total => tarifDasar + biayaJarak;
}
