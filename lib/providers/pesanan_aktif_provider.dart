import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../services/order_service.dart';

/// Pesanan pelanggan yang sedang berjalan, untuk kartu Pesanan Aktif di
/// Beranda. Kartu hanya muncul bila ada pesanan aktif.
class PesananAktifProvider extends ChangeNotifier {
  PesananAktifProvider(this._layanan);

  final OrderService _layanan;

  Order? _order;
  bool _memuat = false;

  Order? get order => _order;
  bool get memuat => _memuat;

  Future<void> muat() async {
    // Tanpa notifyListeners di sini: muat() dipanggil dari initState (saat
    // build) dan kartu tidak menampilkan keadaan memuat.
    _memuat = true;
    try {
      var order = await _layanan.aktifTerbaru();
      // Pencarian yang waktunya sudah habis (mis. aplikasi ditutup saat
      // mencari) dibatalkan otomatis tanpa biaya, supaya tidak menggantung.
      final kedaluwarsa =
          order != null &&
          order.status == OrderStatus.searching &&
          order.searchExpiresAt != null &&
          order.searchExpiresAt!.isBefore(clock.now());
      if (kedaluwarsa) {
        try {
          order = await _layanan.batalkan(order.id);
        } catch (_) {}
      }
      _order = order != null && order.status.aktif ? order : null;
    } catch (_) {
      // Kartu ini pelengkap: bila gagal, Beranda tetap bisa dipakai.
    } finally {
      _memuat = false;
      notifyListeners();
    }
  }

  /// Dipanggil setelah pesanan dibuat / berubah tanpa perlu memuat ulang.
  void perbarui(Order order) {
    _order = order.status.aktif ? order : null;
    notifyListeners();
  }
}
