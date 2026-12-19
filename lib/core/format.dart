import 'package:intl/intl.dart';

final NumberFormat _ribuan = NumberFormat.decimalPattern('id_ID');

/// 50000 → "Rp50.000" (titik ribuan, tanpa spasi). Negatif → "-Rp50.000".
String formatRupiah(int nilai) {
  final angka = _ribuan.format(nilai.abs());
  return nilai < 0 ? '-Rp$angka' : 'Rp$angka';
}

/// (50000, 120000) → "Rp50.000 – Rp120.000". Bila sama, cukup satu angka.
String formatRentangRupiah(int bawah, int atas) {
  if (bawah == atas) return formatRupiah(bawah);
  return '${formatRupiah(bawah)} – ${formatRupiah(atas)}';
}

/// 1.234 → "1,2 km"; di bawah 1 km → "850 m".
String formatJarak(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  final satuDesimal = NumberFormat('0.0', 'id_ID').format(km);
  return '$satuDesimal km';
}

/// 7 → "7 menit"; 75 → "1 jam 15 menit".
String formatMenit(int menit) {
  if (menit < 60) return '$menit menit';
  final jam = menit ~/ 60;
  final sisa = menit % 60;
  return sisa == 0 ? '$jam jam' : '$jam jam $sisa menit';
}

/// 14450 → "14.450 km" (odometer / target servis).
String formatKm(int km) => '${_ribuan.format(km)} km';
