import 'package:flutter/foundation.dart';

import '../models/dealer.dart';
import '../services/dealer_service.dart';

/// Booking dealer yang masih berjalan, untuk kartu di Beranda dan supaya satu
/// kendaraan tidak dibooking dua kali. Dipasang di atas MaterialApp.
class TiketDealerProvider extends ChangeNotifier {
  TiketDealerProvider(this._layanan);

  final DealerService _layanan;

  List<BookingDealer> _berjalan = const [];
  String? _akun;
  int _jumlahSelesai = 0;
  int _mintaPesanan = 0;

  /// Jadwal terdekat dulu.
  List<BookingDealer> get berjalan => _berjalan;

  /// Naik setiap ada servis selesai: jatah gratis di Garasi berubah.
  int get jumlahSelesai => _jumlahSelesai;

  /// Naik setiap tombol "Lihat Pesanan" di tiket ditekan; kerangka pelanggan
  /// lalu membuka tab Pesanan.
  int get mintaPesanan => _mintaPesanan;

  BookingDealer? untukKendaraan(String? id) => id == null
      ? null
      : _berjalan.where((b) => b.kendaraanId == id).firstOrNull;

  /// Dipanggil saat build, jadi tanpa notifyListeners.
  void gantiAkun(String? akun) {
    if (akun == _akun) return;
    _akun = akun;
    _berjalan = const [];
  }

  Future<void> muat() async {
    final akun = _akun;
    try {
      final hasil = await _layanan.berjalan();
      if (akun != _akun) return;
      _berjalan = hasil;
      notifyListeners();
    } catch (_) {
      // Kartu Beranda pelengkap: bila gagal, daftar lama tetap dipakai.
    }
  }

  /// Booking baru dibuat atau berubah di tiket.
  void perbarui(BookingDealer b) {
    if (b.status == StatusDealer.selesai) _jumlahSelesai++;
    _berjalan = [
      ..._berjalan.where((x) => x.id != b.id),
      if (b.status.berjalan) b,
    ]..sort((a, b) => a.jadwal.compareTo(b.jadwal));
    notifyListeners();
  }

  void lihatPesanan() {
    _mintaPesanan++;
    notifyListeners();
  }
}
