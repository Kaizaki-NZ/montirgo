import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';

/// Tahap mendapatkan lokasi pelanggan untuk Beranda & pesanan.
enum StatusLokasi {
  /// Izin belum dicek.
  memeriksa,

  /// Perlu izin / GPS mati: tampilkan layar Izin Lokasi (26).
  perluIzin,

  /// Izin ada, menunggu sinyal GPS.
  mencari,

  /// Posisi sudah ada (dari GPS atau dipilih di peta).
  ada,

  /// GPS tidak dapat posisi dalam 10 detik: tawarkan Pilih di Peta.
  gagal,
}

/// Lokasi pelanggan yang dipakai Beranda, form Darurat, dan pencarian.
/// Tidak ada lokasi bawaan: bila GPS gagal, pengguna memilih sendiri di peta.
class LokasiProvider extends ChangeNotifier {
  LokasiProvider(this._layanan);

  final LocationService _layanan;

  StatusLokasi _status = StatusLokasi.memeriksa;
  IzinLokasi _izin = IzinLokasi.belumDiizinkan;
  LatLng? _posisi;
  String? _alamat;
  bool _dipilihManual = false;
  int _permintaan = 0; // abaikan hasil GPS lama bila sudah diminta ulang

  StatusLokasi get status => _status;
  IzinLokasi get izin => _izin;
  LatLng? get posisi => _posisi;
  String? get alamat => _alamat;
  bool get dipilihManual => _dipilihManual;
  LocationService get layanan => _layanan;

  /// Dipanggil saat Beranda pertama dibuka.
  Future<void> mulai() async {
    _izin = await _layanan.cekIzin();
    if (_izin == IzinLokasi.diizinkan) {
      await perbaruiGps();
    } else {
      _status = StatusLokasi.perluIzin;
      notifyListeners();
    }
  }

  /// Dipanggil layar Izin Lokasi setelah pengguna mengizinkan.
  Future<void> izinDiberikan() async {
    _izin = IzinLokasi.diizinkan;
    await perbaruiGps();
  }

  /// Mengambil posisi GPS terbaru (juga dipakai tombol "Lokasiku").
  Future<void> perbaruiGps() async {
    final nomor = ++_permintaan;
    if (_posisi == null) {
      _status = StatusLokasi.mencari;
      notifyListeners();
    }
    try {
      final titik = await _layanan.posisiSaatIni();
      if (nomor != _permintaan) return;
      _posisi = titik;
      _dipilihManual = false;
      _alamat = null;
      _status = StatusLokasi.ada;
      notifyListeners();
      await _muatAlamat(titik, nomor);
    } catch (_) {
      if (nomor != _permintaan) return;
      // Posisi lama (bila ada) tetap dipakai; hanya beri tahu bila belum ada.
      if (_posisi == null) {
        _status = StatusLokasi.gagal;
        notifyListeners();
      }
    }
  }

  /// Hasil layar Pilih Lokasi di Peta.
  Future<void> pilihManual(LatLng titik, {String? alamat}) async {
    final nomor = ++_permintaan;
    _posisi = titik;
    _dipilihManual = true;
    _alamat = alamat;
    _status = StatusLokasi.ada;
    notifyListeners();
    if (alamat == null) await _muatAlamat(titik, nomor);
  }

  Future<void> _muatAlamat(LatLng titik, int nomor) async {
    final alamat = await _layanan.alamatDari(titik);
    if (nomor != _permintaan) return;
    _alamat = alamat;
    notifyListeners();
  }
}
