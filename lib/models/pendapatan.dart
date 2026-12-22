import 'order.dart';

/// Ringkasan pendapatan bersih mitra (90%) untuk layar 10 Pendapatan.
/// Minggu dimulai hari Senin. Nominal diambil dari `partner_earning` yang
/// dihitung database, bukan dihitung ulang di aplikasi.
class RingkasanPendapatan {
  const RingkasanPendapatan({
    required this.senin,
    required this.indeksHariIni,
    required this.harian,
    required this.orderHariIni,
    required this.mingguLalu,
    required this.selesai,
  });

  /// Senin minggu ini, pukul 00.00.
  final DateTime senin;

  /// 0 = Senin … 6 = Minggu.
  final int indeksHariIni;

  /// Pendapatan Senin–Minggu minggu ini (7 angka).
  final List<int> harian;
  final int orderHariIni;

  /// Total minggu lalu sampai hari & jam yang sama, supaya perbandingan di
  /// awal minggu tidak selalu terlihat turun.
  final int mingguLalu;

  /// Semua order selesai, terbaru dulu.
  final List<Order> selesai;

  DateTime get minggu => DateTime(senin.year, senin.month, senin.day + 6);
  int get mingguIni => harian.fold(0, (jumlah, n) => jumlah + n);
  int get hariIni => harian[indeksHariIni];

  /// Naik/turun dibanding minggu lalu (%). Null bila belum ada pembanding.
  int? get perubahanPersen => mingguLalu == 0
      ? null
      : ((mingguIni - mingguLalu) * 100 / mingguLalu).round();

  factory RingkasanPendapatan.dari(List<Order> semua, DateTime sekarang) {
    final indeks = sekarang.weekday - DateTime.monday;
    final senin = DateTime(
      sekarang.year,
      sekarang.month,
      sekarang.day - indeks,
    );
    final seninLalu = DateTime(senin.year, senin.month, senin.day - 7);
    final batasMingguLalu = DateTime(
      sekarang.year,
      sekarang.month,
      sekarang.day - 7,
      sekarang.hour,
      sekarang.minute,
    );

    final selesai =
        semua.where((o) => o.status == OrderStatus.completed).toList()
          ..sort((a, b) => waktuSelesai(b).compareTo(waktuSelesai(a)));

    final harian = List.filled(7, 0);
    var orderHariIni = 0;
    var mingguLalu = 0;
    for (final o in selesai) {
      final waktu = waktuSelesai(o);
      // Dana yang masih menunggu kekurangan dari pelanggan belum masuk.
      final pendapatan = o.kekurangan > 0 ? 0 : o.partnerEarning ?? 0;
      if (!waktu.isBefore(senin)) {
        final hari = waktu.weekday - DateTime.monday;
        harian[hari] += pendapatan;
        if (hari == indeks) orderHariIni++;
      } else if (!waktu.isBefore(seninLalu) &&
          !waktu.isAfter(batasMingguLalu)) {
        mingguLalu += pendapatan;
      }
    }

    return RingkasanPendapatan(
      senin: senin,
      indeksHariIni: indeks,
      harian: harian,
      orderHariIni: orderHariIni,
      mingguLalu: mingguLalu,
      selesai: selesai,
    );
  }

  static DateTime waktuSelesai(Order o) =>
      (o.completedAt ?? o.createdAt).toLocal();
}
