// Field privat diisi dari parameter bernama publik (bukan this._x).
// ignore_for_file: prefer_initializing_formals

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants.dart';
import '../core/estimasi.dart';
import '../core/geo.dart';
import '../core/pesan_error.dart';
import '../models/order.dart';
import '../models/permintaan_derek.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';
import '../services/catalog_service.dart';
import '../services/vehicle_service.dart';

/// Isian & estimasi form Pesan Derek (layar 7). Satu provider per form, jadi
/// kembali dari layar pilih lokasi tidak menghapus isian.
class DerekProvider extends ChangeNotifier {
  DerekProvider({
    required CatalogService katalog,
    required VehicleService kendaraan,
    required LatLng jemput,
    String? alamatJemput,
    Order? lama,
  }) : _katalog = katalog,
       _kendaraan = kendaraan,
       _jemput = jemput,
       _alamatJemput = alamatJemput,
       _lama = lama,
       _tujuan = lama?.titikTujuan ?? lama?.saranDerek?.tujuan,
       _alamatTujuan = lama?.titikTujuan != null
           ? lama?.dropoffAddress
           : lama?.saranDerek?.alamatTujuan;

  final CatalogService _katalog;
  final VehicleService _kendaraan;

  /// Pesanan yang isiannya dipakai lagi: Darurat yang tidak menemukan montir
  /// (kendaraannya), Derek dari Riwayat (kendaraan & tujuannya), atau order
  /// montir yang disarankan derek (kendaraan & tujuan saran montir).
  final Order? _lama;

  /// Lanjutan dari order montir yang dereknya disetujui pelanggan.
  bool get lanjutanMontir => _lama?.derekDisetujui ?? false;

  LatLng _jemput;
  String? _alamatJemput;
  LatLng? _tujuan;
  String? _alamatTujuan;

  bool _memuat = true;
  String? _galatMuat;
  List<Vehicle> _garasi = const [];
  Vehicle? _kendaraanDipilih;
  VehicleType _jenisLain = VehicleType.motor;
  final Map<VehicleType, ServicePackage> _paketPerJenis = {};

  LatLng get jemput => _jemput;
  String? get alamatJemput => _alamatJemput;
  LatLng? get tujuan => _tujuan;
  String? get alamatTujuan => _alamatTujuan;
  bool get memuat => _memuat;
  String? get galatMuat => _galatMuat;
  List<Vehicle> get garasi => _garasi;

  /// Null = "Kendaraan lain" (tidak dari Garasi).
  Vehicle? get kendaraanDipilih => _kendaraanDipilih;
  VehicleType get jenisKendaraan => _kendaraanDipilih?.type ?? _jenisLain;
  ServicePackage? get paket => _paketPerJenis[jenisKendaraan];

  /// Tujuan ada tetapi hampir sama dengan titik jemput: kemungkinan besar
  /// pengguna lupa menggeser peta.
  bool get tujuanTerlaluDekat {
    final t = _tujuan;
    return t != null &&
        haversineKm(
              _jemput.latitude,
              _jemput.longitude,
              t.latitude,
              t.longitude,
            ) <
            kJarakMinDerekKm;
  }

  /// Null bila tujuan belum dipilih atau terlalu dekat.
  EstimasiDerek? get estimasi {
    final t = _tujuan;
    final p = paket;
    if (t == null || p == null || tujuanTerlaluDekat) return null;
    return EstimasiDerek.antara(
      _jemput,
      t,
      tarifDasar: p.basePrice,
      tarifPerKm: p.pricePerKm,
    );
  }

  Future<void> muat() async {
    // Pemanggilan pertama terjadi di tengah build; beri tahu pendengar hanya
    // saat memuat ulang ("Coba Lagi").
    if (!_memuat || _galatMuat != null) {
      _memuat = true;
      _galatMuat = null;
      notifyListeners();
    }
    try {
      for (final jenis in VehicleType.values) {
        final daftar = await _katalog.paket(ServiceType.towing, jenis);
        if (daftar.isNotEmpty) _paketPerJenis[jenis] = daftar.first;
      }
      _garasi = await _kendaraan.milikSaya();
      _pilihAwal();
    } catch (e) {
      _galatMuat = pesanError(e);
    } finally {
      _memuat = false;
      notifyListeners();
    }
  }

  /// Kendaraan dari pesanan lama bila ada, selain itu kendaraan utama.
  void _pilihAwal() {
    final lama = _lama;
    if (lama == null) {
      _kendaraanDipilih = _garasi.firstOrNull;
      return;
    }
    _kendaraanDipilih = _garasi
        .where((k) => k.id == lama.vehicleId)
        .firstOrNull;
    _jenisLain = lama.jenisKendaraan ?? _jenisLain;
  }

  void pilihKendaraan(Vehicle? kendaraan) {
    if (kendaraan == null) _jenisLain = jenisKendaraan;
    _kendaraanDipilih = kendaraan;
    notifyListeners();
  }

  /// Tombol Motor/Mobil: pakai kendaraan pertama jenis itu di Garasi bila
  /// ada, selain itu "Kendaraan lain" dengan jenis tersebut.
  void pilihJenis(VehicleType jenis) {
    if (jenis == jenisKendaraan) return;
    _jenisLain = jenis;
    _kendaraanDipilih = _garasi.where((k) => k.type == jenis).firstOrNull;
    notifyListeners();
  }

  void ubahJemput(LatLng titik, {String? alamat}) {
    _jemput = titik;
    _alamatJemput = alamat;
    notifyListeners();
  }

  void ubahTujuan(LatLng titik, {String? alamat}) {
    _tujuan = titik;
    _alamatTujuan = alamat;
    notifyListeners();
  }

  /// Isian siap dikirim. Null bila tujuan belum benar.
  PermintaanDerek? permintaan() {
    final e = estimasi;
    if (e == null) return null;
    return PermintaanDerek(
      jemput: _jemput,
      alamatJemput: _alamatJemput,
      tujuan: _tujuan!,
      alamatTujuan: _alamatTujuan,
      kendaraan: _kendaraanDipilih,
      paket: paket!,
      estimasi: e,
      asalOrderId: lanjutanMontir ? _lama?.id : null,
    );
  }
}
