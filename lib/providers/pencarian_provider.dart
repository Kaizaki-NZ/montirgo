// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../core/pesan_error.dart';
import '../models/order.dart';
import '../services/notification_service.dart';
import '../services/order_service.dart';

/// Layar Mencari Montir (23): memantau pesanan secara realtime dan menghitung
/// mundur 3 menit. Hitung mundur dihitung di aplikasi (desain teknis 2.1);
/// saat habis, aplikasi meminta database membatalkan dengan alasan no_partner.
class PencarianProvider extends ChangeNotifier {
  PencarianProvider(
    this._layanan,
    Order awal, {
    NotificationService? notifikasi,
  }) : _notifikasi = notifikasi,
       _order = awal {
    _batas = _hitungBatas(awal);
    _sub = _layanan
        .pantau(awal.id)
        .listen(
          _terima,
          onError: (_) {
            // Realtime putus: hitung mundur tetap jalan, status dicek saat waktu habis.
          },
        );
    _detik = Timer.periodic(const Duration(seconds: 1), (_) => _tik());
  }

  final OrderService _layanan;
  final NotificationService? _notifikasi;
  late final StreamSubscription<Order> _sub;
  late final Timer _detik;

  Order _order;
  late DateTime _batas;
  bool _membatalkan = false;
  bool _mengakhiri = false;
  String? _galat;

  Order get order => _order;
  bool get membatalkan => _membatalkan;
  String? get galat => _galat;

  Duration get sisa {
    final s = _batas.difference(clock.now());
    return s.isNegative ? Duration.zero : s;
  }

  /// Batas waktu dari database, dibatasi maksimal 3 menit dari sekarang
  /// supaya jam HP yang tidak tepat tidak membuat hitung mundur aneh.
  DateTime _hitungBatas(Order o) {
    final maks = clock.now().add(kBatasCariDarurat);
    final dariServer = o.searchExpiresAt;
    if (dariServer == null || dariServer.isAfter(maks)) return maks;
    return dariServer;
  }

  void _terima(Order masuk) {
    // Baris realtime tidak membawa nama paket & kendaraan; ambil dari yang lama.
    final baru = masuk.lengkapiDari(_order);
    final batasBerubah = baru.searchExpiresAt != _order.searchExpiresAt;
    final baruDiterima =
        _order.status == OrderStatus.searching && baru.status.ditangani;
    if (baruDiterima) {
      HapticFeedback.mediumImpact();
      _notifikasi?.tampilkan(
        id: baru.id.hashCode,
        judul: '${baru.sebutanMitra} ditemukan!',
        isi: '${baru.sebutanMitra} menerima pesananmu dan bersiap berangkat.',
      );
    }
    _order = baru;
    final masihMencari = baru.status == OrderStatus.searching;
    if (batasBerubah && masihMencari) {
      _batas = _hitungBatas(baru);
    }
    notifyListeners();
  }

  void _tik() {
    if (_order.status != OrderStatus.searching) return;
    if (sisa == Duration.zero) {
      _waktuHabis();
    } else {
      notifyListeners();
    }
  }

  /// Waktu habis: database mencatat cancel_reason = no_partner bila batas
  /// waktunya juga sudah lewat di server. Bila jam HP lebih cepat, coba lagi
  /// beberapa detik kemudian.
  Future<void> _waktuHabis() async {
    if (_mengakhiri) return;
    _mengakhiri = true;
    try {
      _order = (await _layanan.batalkan(_order.id)).lengkapiDari(_order);
      notifyListeners();
    } catch (_) {
      try {
        _order = await _layanan.ambil(
          _order.id,
        ); // mungkin sudah diterima mitra
        notifyListeners();
      } catch (_) {}
      _batas = clock.now().add(const Duration(seconds: 3));
    } finally {
      _mengakhiri = false;
    }
  }

  /// Pelanggan membatalkan sendiri (alasan wajib). True bila berhasil.
  Future<bool> batalkan(String alasan) async {
    _membatalkan = true;
    _galat = null;
    notifyListeners();
    try {
      _order = (await _layanan.batalkan(
        _order.id,
        catatan: alasan,
      )).lengkapiDari(_order);
      return true;
    } catch (e) {
      _galat = pesanError(e);
      return false;
    } finally {
      _membatalkan = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    _detik.cancel();
    super.dispose();
  }
}
