import 'package:flutter/widgets.dart' show Locale;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';

/// Keadaan izin lokasi, disederhanakan untuk layar Izin Lokasi (26).
enum IzinLokasi {
  diizinkan,
  belumDiizinkan,

  /// Pengguna memilih "Jangan tanya lagi": hanya bisa diubah di Pengaturan HP.
  ditolakPermanen,

  /// Izin ada, tapi GPS / layanan lokasi HP dimatikan.
  gpsMati,
}

/// Izin & posisi GPS lewat paket geolocator.
class LocationService {
  Future<IzinLokasi> cekIzin() async {
    final izin = await Geolocator.checkPermission();
    return _ubah(izin);
  }

  /// Menampilkan dialog izin bawaan Android.
  Future<IzinLokasi> mintaIzin() async {
    final izin = await Geolocator.requestPermission();
    return _ubah(izin);
  }

  Future<IzinLokasi> _ubah(LocationPermission izin) async {
    switch (izin) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        final gpsAktif = await Geolocator.isLocationServiceEnabled();
        return gpsAktif ? IzinLokasi.diizinkan : IzinLokasi.gpsMati;
      case LocationPermission.deniedForever:
        return IzinLokasi.ditolakPermanen;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return IzinLokasi.belumDiizinkan;
    }
  }

  Future<void> bukaPengaturanAplikasi() => Geolocator.openAppSettings();

  Future<void> bukaPengaturanLokasi() => Geolocator.openLocationSettings();

  /// Posisi GPS saat ini. Melempar error bila belum dapat sinyal dalam
  /// [batas] (lihat kBatasTungguGps); pemanggil lalu menawarkan pilih manual.
  Future<LatLng> posisiSaatIni({Duration batas = kBatasTungguGps}) async {
    final posisi = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: batas,
      ),
    );
    return LatLng(posisi.latitude, posisi.longitude);
  }

  /// Alamat singkat dari koordinat lewat geocoder bawaan HP (gratis, tanpa
  /// API key). Null bila tidak ditemukan atau tidak ada internet.
  Future<String?> alamatDari(LatLng titik) async {
    try {
      final hasil = await Geocoding(locale: const Locale('id', 'ID'))
          .placemarkFromCoordinates(titik.latitude, titik.longitude);
      if (hasil.isEmpty) return null;
      final p = hasil.first;
      // Di Android, `street` sering berisi alamat lengkap; ambil bagian
      // pertamanya saja ("Jl. Masjid No.644"), lalu kelurahan & kecamatan.
      final jalan = p.street?.split(',').first.trim();
      final bagian = <String>{
        for (final s in [
          jalan,
          p.subLocality,
          p.locality,
          p.subAdministrativeArea,
        ])
          if (s != null && s.isNotEmpty && !s.contains('+')) s.trim(),
      };
      return bagian.isEmpty ? null : bagian.take(3).join(', ');
    } catch (_) {
      return null;
    }
  }
}
