import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../core/geo.dart';
import '../core/pesan_error.dart';
import '../models/order.dart';
import '../services/order_service.dart';
import 'pemberitahu_status.dart';

/// Lacak Montir (layar 5): status pesanan dan posisi mitra secara realtime.
class LacakProvider extends ChangeNotifier {
  LacakProvider(this._pesanan, this._pemberitahu, Order awal) : _order = awal {
    _pemberitahu.catat(awal);
    _subOrder = _pesanan.pantau(awal.id).listen(_terima, onError: (_) {});
    _subPosisi = _pesanan.pantauPosisiMitra(awal.id).listen((p) {
      _posisiMitra = p;
      notifyListeners();
    }, onError: (_) {});
    // Pesanan dari layar Mencari belum membawa nama & HP mitra.
    if (awal.relasi.namaMitra == null) muatUlang();
  }

  final OrderService _pesanan;
  final PemberitahuStatus _pemberitahu;
  late final StreamSubscription<Order> _subOrder;
  late final StreamSubscription<LatLng?> _subPosisi;

  Order _order;
  LatLng? _posisiMitra;
  bool _memproses = false;
  bool _dibuang = false;
  String? _galat;

  Order get order => _order;
  LatLng? get posisiMitra => _posisiMitra;
  bool get memproses => _memproses;
  String? get galat => _galat;

  /// Estimasi menit tiba: jarak jalan ÷ 25 km/jam (kecepatan kota), min 1.
  int? get estimasiMenit {
    final p = _posisiMitra;
    if (p == null || _order.status != OrderStatus.onTheWay) return null;
    final km = estimasiJarakJalanKm(
      p.latitude,
      p.longitude,
      _order.pickupLat,
      _order.pickupLng,
    );
    final menit = (km / 25 * 60).ceil();
    return menit < 1 ? 1 : menit;
  }

  /// Mengambil pesanan lengkap (dengan nama & HP mitra), juga setelah
  /// internet kembali.
  Future<void> muatUlang() async {
    try {
      final terbaru = await _pesanan.ambil(_order.id);
      if (_dibuang) return;
      _order = terbaru;
      _pemberitahu.beriTahu(terbaru);
      notifyListeners();
    } catch (_) {}
  }

  void _terima(Order masuk) {
    final lama = _order;
    _order = masuk.lengkapiDari(lama);
    _pemberitahu.beriTahu(_order);
    if (lama.status != _order.status) {
      // Mitra berganti (dibatalkan mitra lalu diterima mitra lain).
      if (_order.partnerId != lama.partnerId) muatUlang();
    }
    notifyListeners();
  }

  /// Servis Berkala: mitra tidak menjawab dalam 2 jam. Database mencatatnya
  /// `no_partner` tanpa biaya. Gagal (mis. jam HP lebih cepat dari server)
  /// dibiarkan; pemanggil mencoba lagi nanti.
  Future<void> batalkanBilaKedaluwarsa() async {
    if (_memproses || !_order.kedaluwarsa(clock.now())) return;
    _memproses = true;
    try {
      _order = (await _pesanan.batalkan(_order.id)).lengkapiDari(_order);
      _pemberitahu.catat(_order);
    } catch (_) {
    } finally {
      _memproses = false;
      notifyListeners();
    }
  }

  /// Pelanggan membatalkan (hanya sebelum dikerjakan, alasan wajib).
  Future<bool> batalkan(String alasan) =>
      _jalankan(() => _pesanan.batalkan(_order.id, catatan: alasan));

  /// Menjawab saran derek dari montir (layar 28).
  Future<bool> jawabDerek({required bool setuju}) =>
      _jalankan(() => _pesanan.jawabDerek(_order.id, setuju: setuju));

  /// Menjawab harga yang diajukan mitra (KartuAjuanHarga).
  Future<bool> jawabHarga({required bool setuju}) =>
      _jalankan(() => _pesanan.jawabHarga(_order.id, setuju: setuju));

  Future<bool> _jalankan(Future<Order> Function() aksi) async {
    _memproses = true;
    _galat = null;
    notifyListeners();
    try {
      _order = (await aksi()).lengkapiDari(_order);
      _pemberitahu.catat(_order);
      return true;
    } catch (e) {
      _galat = pesanError(e);
      return false;
    } finally {
      _memproses = false;
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (!_dibuang) super.notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    _subOrder.cancel();
    _subPosisi.cancel();
    super.dispose();
  }
}
