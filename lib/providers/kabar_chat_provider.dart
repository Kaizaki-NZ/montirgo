import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/order.dart';
import '../models/pesan.dart';
import '../services/chat_service.dart';
import '../services/notification_service.dart';

/// Pesan chat yang belum dibaca di semua order: angka pada tombol chat, dan
/// notifikasi saat pesan masuk selagi layar chat-nya tidak dibuka.
class KabarChatProvider extends ChangeNotifier {
  KabarChatProvider(this._chat, this._notifikasi) {
    // Pesan yang masuk selagi aplikasi di latar tidak selalu sampai lewat
    // realtime, jadi dimuat ulang saat aplikasi dibuka lagi.
    _siklus = AppLifecycleListener(onResume: muat);
  }

  final ChatService _chat;
  final NotificationService _notifikasi;
  late final AppLifecycleListener _siklus;

  String? _akun;
  StreamSubscription<void>? _sub;
  List<Pesan> _belum = const [];

  /// Id yang sudah diketahui. Null = muatan pertama, belum perlu notifikasi.
  Set<String>? _dikenal;
  String? _orderTerbuka;
  bool _memuat = false;
  bool _ulangi = false;
  bool _dibuang = false;

  /// Id pengguna yang login (pelanggan atau mitra).
  String? get akun => _akun;

  /// Akun berganti atau keluar. Dipanggil saat build, jadi tanpa
  /// notifyListeners; muat() memberi tahu setelah datanya sampai.
  void gantiAkun(String? akun) {
    if (akun == _akun) return;
    _akun = akun;
    _belum = const [];
    _dikenal = null;
    _orderTerbuka = null;
    _sub?.cancel();
    _sub = null;
    if (akun == null) return;
    _sub = _chat.perubahan().listen((_) => muat(), onError: (_) {});
    muat();
  }

  /// Jumlah pesan belum dibaca dari lawan bicara saat ini di [o].
  int jumlah(Order o) {
    final lawan = _akun == o.customerId ? o.partnerId : o.customerId;
    return _belum.where((p) => p.orderId == o.id && p.senderId == lawan).length;
  }

  /// Layar chat [orderId] sedang dilihat: pesannya tidak perlu notifikasi.
  void bukaChat(String orderId) => _orderTerbuka = orderId;

  void tutupChat(String orderId) {
    if (_orderTerbuka == orderId) _orderTerbuka = null;
  }

  Future<void> muat() async {
    final akun = _akun;
    if (akun == null || _dibuang) return;
    if (_memuat) {
      _ulangi = true; // ada perubahan selagi memuat
      return;
    }
    _memuat = true;
    try {
      final baru = await _chat.belumDibaca(akun);
      if (akun == _akun && !_dibuang) {
        _beriTahu(baru);
        _belum = baru;
        notifyListeners();
      }
    } catch (_) {
      // Pelengkap: chat tetap bisa dibuka dari tombolnya.
    } finally {
      _memuat = false;
      if (_ulangi || akun != _akun) {
        _ulangi = false;
        unawaited(muat());
      }
    }
  }

  void _beriTahu(List<Pesan> baru) {
    final dikenal = _dikenal;
    _dikenal = {...?dikenal, for (final p in baru) p.id};
    if (dikenal == null) return;
    // Satu notifikasi per order, berisi pesan terakhirnya.
    final terakhir = <String, Pesan>{
      for (final p in baru)
        if (!dikenal.contains(p.id) && p.orderId != _orderTerbuka) p.orderId: p,
    };
    for (final p in terakhir.values) {
      _notifikasi.tampilkan(
        id: 'chat-${p.orderId}'.hashCode,
        judul: p.namaPengirim ?? 'Pesan baru',
        isi: p.ringkas,
      );
    }
  }

  @override
  void dispose() {
    _dibuang = true;
    _siklus.dispose();
    _sub?.cancel();
    super.dispose();
  }
}
