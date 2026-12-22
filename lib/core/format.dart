import 'package:clock/clock.dart';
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

/// Sisa waktu hitung mundur: 25 detik → "0:25", 3 menit → "3:00".
String formatSisa(Duration sisa) {
  // Dibulatkan ke atas: 29,6 detik tampil "0:30", baru habis di "0:00".
  final detik = (sisa.inMilliseconds + 999) ~/ 1000;
  return '${detik ~/ 60}:${(detik % 60).toString().padLeft(2, '0')}';
}

/// "4,7" untuk rating (koma desimal).
String formatRating(double rating) =>
    rating.toStringAsFixed(1).replaceAll('.', ',');

const _namaBulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// 12 Des 2026 (nama bulan ditulis manual supaya tidak perlu memuat data
/// locale intl di awal aplikasi).
String formatTanggal(DateTime waktu) {
  final w = waktu.toLocal();
  return '${w.day} ${_namaBulan[w.month - 1]} ${w.year}';
}

/// 12 Des 2026, 14.05
String formatTanggalJam(DateTime waktu) {
  final w = waktu.toLocal();
  final jam =
      '${w.hour.toString().padLeft(2, '0')}.'
      '${w.minute.toString().padLeft(2, '0')}';
  return '${formatTanggal(w)}, $jam';
}

/// 17 Des • 10.42 (baris riwayat, tanpa tahun).
String formatTanggalJamSingkat(DateTime waktu) {
  final w = waktu.toLocal();
  return '${w.day} ${_namaBulan[w.month - 1]} • '
      '${w.hour.toString().padLeft(2, '0')}.'
      '${w.minute.toString().padLeft(2, '0')}';
}

/// "baru saja", "12 menit lalu", "2 jam lalu", "3 hari lalu".
String formatLalu(DateTime waktu) {
  final d = clock.now().difference(waktu);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inHours < 1) return '${d.inMinutes} menit lalu';
  if (d.inDays < 1) return '${d.inHours} jam lalu';
  return '${d.inDays} hari lalu';
}

/// Huruf awal nama (maks. dua): "Rina Wulandari" → "RW".
String inisial(String nama) {
  final kata = nama.trim().split(RegExp(r'\s+')).where((k) => k.isNotEmpty);
  if (kata.isEmpty) return '?';
  return kata.take(2).map((k) => k[0].toUpperCase()).join();
}

const _namaHari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// "Sel" (hari singkat, Senin–Minggu).
String formatHari(DateTime waktu) => _namaHari[waktu.toLocal().weekday - 1];

/// "09.00".
String formatJam(DateTime waktu) {
  final w = waktu.toLocal();
  return '${w.hour.toString().padLeft(2, '0')}.'
      '${w.minute.toString().padLeft(2, '0')}';
}

/// Jadwal servis: "Sel, 22 Des • 10.00".
String formatJadwal(DateTime waktu) {
  final w = waktu.toLocal();
  return '${formatHari(w)}, ${w.day} ${_namaBulan[w.month - 1]} • '
      '${formatJam(w)}';
}

/// "21 – 27 Des 2026"; beda bulan "28 Des – 3 Jan 2027".
String formatRentangTanggal(DateTime awal, DateTime akhir) {
  final a = awal.toLocal();
  final bulanSama = a.month == akhir.toLocal().month;
  final teksAwal = bulanSama
      ? '${a.day}'
      : '${a.day} ${_namaBulan[a.month - 1]}';
  return '$teksAwal – ${formatTanggal(akhir)}';
}

/// 36000 → "36"; 27900 → "27,9" (label grafik "Dalam ribuan").
String formatDalamRibuan(int nilai) =>
    NumberFormat('#,##0.#', 'id_ID').format(nilai / 1000);
