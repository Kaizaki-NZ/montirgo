import 'package:flutter/foundation.dart';

import '../core/pesan_error.dart';
import '../models/mitra_favorit.dart';
import '../services/favorit_service.dart';

/// Mitra favorit pelanggan yang login, dipakai tombol hati di layar 14 & 16 dan
/// daftar Mitra Favorit. Dipasang di atas MaterialApp.
class FavoritProvider extends ChangeNotifier {
  FavoritProvider(this._layanan);

  final FavoritService _layanan;

  String? _akun;
  List<MitraFavorit>? _daftar;
  Set<String> _id = {};
  final _proses = <String>{};
  bool _memuat = false;
  String? _galat;

  /// Hati yang ditekan sejak daftar terakhir diminta, supaya hasil muat yang
  /// datang belakangan tidak menimpa perubahan yang lebih baru.
  final _ubahan = <String, bool>{};

  /// Hasil muat terakhir. Mitra yang baru dilepas tetap ada di sini sampai
  /// dimuat ulang, jadi hatinya masih bisa ditekan lagi. Null = belum dimuat.
  List<MitraFavorit>? get daftar => _daftar;
  bool get memuat => _memuat;
  String? get galat => _galat;

  bool adalah(String mitraId) => _id.contains(mitraId);

  /// Dipanggil saat build, jadi tanpa notifyListeners.
  void gantiAkun(String? akun) {
    if (akun == _akun) return;
    _akun = akun;
    _daftar = null;
    _id = {};
    _proses.clear();
    _ubahan.clear();
    _memuat = false;
    _galat = null;
  }

  Future<void> muat() async {
    final akun = _akun;
    if (akun == null || _memuat) return;
    _memuat = true;
    _ubahan.removeWhere((id, _) => !_proses.contains(id));
    if (_galat != null) {
      _galat = null;
      notifyListeners();
    }
    try {
      final hasil = await _layanan.daftar();
      if (akun != _akun) return;
      _daftar = hasil;
      _id = {
        for (final m in hasil)
          if (_ubahan[m.id] ?? true) m.id,
        for (final u in _ubahan.entries)
          if (u.value) u.key,
      };
    } catch (e) {
      if (akun != _akun) return;
      _galat = pesanError(e);
    }
    _memuat = false;
    notifyListeners();
  }

  /// Hati langsung berubah, lalu dikembalikan bila gagal disimpan.
  /// Mengembalikan pesan kesalahan, atau null bila berhasil.
  Future<String?> ubah(String mitraId) async {
    if (!_proses.add(mitraId)) return null; // masih menyimpan ketukan tadi
    final akun = _akun;
    final favorit = !adalah(mitraId);
    _atur(mitraId, favorit);
    String? galat;
    try {
      await _layanan.ubah(mitraId, favorit: favorit);
    } catch (e) {
      galat = pesanError(e);
    }
    if (akun != _akun) return null;
    _proses.remove(mitraId);
    if (galat != null) _atur(mitraId, !favorit);
    return galat;
  }

  void _atur(String mitraId, bool favorit) {
    _ubahan[mitraId] = favorit;
    favorit ? _id.add(mitraId) : _id.remove(mitraId);
    notifyListeners();
  }
}
