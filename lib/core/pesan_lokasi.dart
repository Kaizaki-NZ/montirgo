import 'package:latlong2/latlong.dart';

import '../models/order.dart';
import 'format.dart';

/// Tautan Google Maps ke satu titik. Titiknya tetap, tidak ikut bergerak.
String tautanPeta(LatLng titik) =>
    'https://maps.google.com/?q=${titik.latitude.toStringAsFixed(6)},'
    '${titik.longitude.toStringAsFixed(6)}';

/// Pesan untuk keluarga dari sheet Keamanan (layar 15). [gps] false = posisi
/// HP belum didapat, jadi yang dikirim titik jemput pesanan.
String pesanLokasi(
  Order o,
  LatLng titik, {
  required DateTime waktu,
  required bool gps,
}) {
  final r = o.relasi;
  final kendaraan = [?r.namaKendaraan, ?r.platNomor].join(' ');
  return [
    'Aku sedang memakai layanan MontirGo.',
    '${gps ? 'Posisiku' : 'Titik jemputku'} pukul ${formatJam(waktu)}: '
        '${tautanPeta(titik)}',
    if (r.namaMitra != null) '${o.sebutanMitra}: ${r.namaMitra}',
    'Layanan: ${o.judul}${kendaraan.isEmpty ? '' : ' ($kendaraan)'}',
  ].join('\n');
}
