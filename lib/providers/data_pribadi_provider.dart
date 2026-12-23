import 'package:flutter/foundation.dart';

import '../core/pesan_error.dart';
import '../models/alamat_tersimpan.dart';
import '../models/kontak_darurat.dart';
import '../services/data_pribadi_service.dart';

/// Daftar kecil milik pelanggan yang login. Dimuat saat pertama dibutuhkan dan
/// dipasang di atas MaterialApp supaya semua layar memakai data yang sama.
abstract class DaftarPribadiProvider<T> extends ChangeNotifier {
  String? _akun;
  List<T>? _daftar;
  bool _memuat = false;
  String? _galat;
  int _nomor = 0; // hasil muat yang lebih lama diabaikan

  /// Null = belum pernah berhasil dimuat.
  List<T>? get daftar => _daftar;
  bool get memuat => _memuat;
  String? get galat => _galat;
  bool get penuh => (_daftar?.length ?? 0) >= maksimal;

  /// Sama dengan batas di database (batasi_data_pribadi).
  int get maksimal;

  Future<List<T>> ambil();
  Future<void> kirim(T isi);
  Future<void> buang(T isi);

  /// Dipanggil saat build, jadi tanpa notifyListeners.
  void gantiAkun(String? akun) {
    if (akun == _akun) return;
    _akun = akun;
    _nomor++;
    _daftar = null;
    _memuat = false;
    _galat = null;
  }

  Future<void> muatBilaPerlu() async {
    if (_daftar == null && !_memuat) await muat();
  }

  Future<void> muat() async {
    if (_akun == null) return;
    final nomor = ++_nomor;
    _memuat = true;
    if (_galat != null) {
      _galat = null;
      notifyListeners();
    }
    try {
      final hasil = await ambil();
      if (nomor != _nomor) return;
      _daftar = hasil;
    } catch (e) {
      if (nomor != _nomor) return;
      _galat = pesanError(e);
    }
    _memuat = false;
    notifyListeners();
  }

  /// Mengembalikan pesan kesalahan, atau null bila berhasil.
  Future<String?> simpan(T isi) => _ubah(() => kirim(isi));
  Future<String?> hapus(T isi) => _ubah(() => buang(isi));

  Future<String?> _ubah(Future<void> Function() aksi) async {
    try {
      await aksi();
    } catch (e) {
      return pesanError(e);
    }
    await muat();
    return null;
  }
}

class AlamatProvider extends DaftarPribadiProvider<AlamatTersimpan> {
  AlamatProvider(this._layanan);

  final DataPribadiService _layanan;

  @override
  int get maksimal => 10;

  @override
  Future<List<AlamatTersimpan>> ambil() => _layanan.daftarAlamat();

  @override
  Future<void> kirim(AlamatTersimpan isi) => _layanan.simpanAlamat(isi);

  @override
  Future<void> buang(AlamatTersimpan isi) => _layanan.hapusAlamat(isi.id);
}

class KontakDaruratProvider extends DaftarPribadiProvider<KontakDarurat> {
  KontakDaruratProvider(this._layanan);

  final DataPribadiService _layanan;

  @override
  int get maksimal => 3;

  @override
  Future<List<KontakDarurat>> ambil() => _layanan.daftarKontak();

  @override
  Future<void> kirim(KontakDarurat isi) => _layanan.simpanKontak(isi);

  @override
  Future<void> buang(KontakDarurat isi) => _layanan.hapusKontak(isi.id);
}
