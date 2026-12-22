import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/vehicle.dart';
import '../services/vehicle_service.dart';

/// Lama SnackBar "Urungkan" setelah kendaraan digeser (MASTER.md bagian 4).
const kDurasiUrungkan = Duration(seconds: 4);

/// Hapus permanen menunggu sedikit lebih lama dari SnackBar. Hitungan SnackBar
/// baru mulai setelah animasinya masuk, jadi tanpa jeda ini "Urungkan" masih
/// bisa ditekan saat kendaraannya sudah terlanjur dihapus.
const kTundaHapus = Duration(seconds: 5);

/// Isi Garasi pelanggan, dipakai bersama oleh tab Garasi dan Beranda.
///
/// Hapus dibuat tertunda: kendaraan langsung hilang dari daftar, tetapi baru
/// dihapus di database setelah [kTundaHapus]. Dengan begitu "Urungkan"
/// cukup mengembalikannya ke daftar, dan pesanan lama tidak kehilangan
/// tautan ke kendaraannya.
class GarasiProvider extends ChangeNotifier {
  GarasiProvider(this._layanan);

  final VehicleService _layanan;

  List<Vehicle> _daftar = const [];
  Map<String, int> _servisTerakhir = const {};
  bool _memuat = false;
  bool _sudahDimuat = false;
  String? _galat;
  bool _dibuang = false;
  final _tertunda = <String, ({Vehicle kendaraan, int posisi, Timer timer})>{};

  List<Vehicle> get daftar => _daftar;
  bool get memuat => _memuat;
  bool get sudahDimuat => _sudahDimuat;
  String? get galat => _galat;

  /// Kendaraan utama, atau kendaraan pertama bila belum ada yang ditandai.
  Vehicle? get utama {
    if (_daftar.isEmpty) return null;
    return _daftar.firstWhere((v) => v.isPrimary, orElse: () => _daftar.first);
  }

  /// Odometer servis terakhir kendaraan ini (km), bila pernah dicatat.
  int? servisTerakhir(String vehicleId) => _servisTerakhir[vehicleId];

  Future<void> muat() async {
    _memuat = true;
    _galat = null;
    notifyListeners();
    try {
      final hasil = await _layanan.milikSaya();
      // Kendaraan yang sedang menunggu dihapus jangan muncul lagi.
      _daftar = hasil.where((v) => !_tertunda.containsKey(v.id)).toList();
      _servisTerakhir = await _layanan.servisTerakhir().catchError(
        (_) => <String, int>{},
      );
      _sudahDimuat = true;
    } catch (_) {
      _galat = 'Garasi belum bisa dimuat. Periksa koneksi lalu coba lagi.';
    } finally {
      _memuat = false;
      if (!_dibuang) notifyListeners();
    }
  }

  /// Menghilangkan kendaraan dari daftar dan menjadwalkan hapus permanen.
  void hapus(Vehicle kendaraan) {
    final posisi = _daftar.indexWhere((v) => v.id == kendaraan.id);
    if (posisi < 0) return;
    _daftar = [..._daftar]..removeAt(posisi);
    _tertunda[kendaraan.id] = (
      kendaraan: kendaraan,
      posisi: posisi,
      timer: Timer(kTundaHapus, () => _hapusPermanen(kendaraan.id)),
    );
    notifyListeners();
  }

  /// Membatalkan hapus selama SnackBar "Urungkan" masih tampil.
  void urungkan(String vehicleId) {
    final item = _tertunda.remove(vehicleId);
    if (item == null) return;
    item.timer.cancel();
    final posisi = item.posisi.clamp(0, _daftar.length);
    _daftar = [..._daftar]..insert(posisi, item.kendaraan);
    notifyListeners();
  }

  Future<void> _hapusPermanen(String vehicleId) async {
    final item = _tertunda.remove(vehicleId);
    if (item == null) return;
    try {
      await _layanan.hapus(vehicleId);
    } catch (_) {
      if (_dibuang) return;
      // Gagal di server: kembalikan supaya daftar tidak berbohong.
      final posisi = item.posisi.clamp(0, _daftar.length);
      _daftar = [..._daftar]..insert(posisi, item.kendaraan);
      _galat = 'Kendaraan gagal dihapus. Coba lagi.';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _dibuang = true;
    // Hapus yang masih tertunda tetap dijalankan saat keluar akun.
    for (final id in _tertunda.keys.toList()) {
      _tertunda[id]!.timer.cancel();
      _layanan.hapus(id).catchError((_) {});
    }
    _tertunda.clear();
    super.dispose();
  }
}
