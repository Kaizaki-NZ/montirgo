import 'package:geolocator/geolocator.dart';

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
}
