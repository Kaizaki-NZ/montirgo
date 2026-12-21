// Field privat diisi dari parameter bernama publik (bukan this._x).
// ignore_for_file: prefer_initializing_formals

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../core/estimasi.dart';
import '../core/pesan_error.dart';
import '../models/permintaan_darurat.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';
import '../services/catalog_service.dart';
import '../services/order_service.dart';
import '../services/vehicle_service.dart';

/// Isian & estimasi form Darurat (layar 4). Satu provider per form, jadi
/// kembali dari layar berikutnya tidak menghapus isian.
class DaruratProvider extends ChangeNotifier {
  DaruratProvider({
    required CatalogService katalog,
    required VehicleService kendaraan,
    required OrderService pesanan,
    required LatLng lokasi,
    String? alamat,
  }) : _katalog = katalog,
       _kendaraan = kendaraan,
       _pesanan = pesanan,
       _lokasi = lokasi,
       _alamat = alamat;

  final CatalogService _katalog;
  final VehicleService _kendaraan;
  final OrderService _pesanan;
  LatLng _lokasi;
  String? _alamat;

  bool _memuat = true;
  String? _galatMuat;
  List<Vehicle> _garasi = const [];
  Vehicle? _kendaraanDipilih;
  VehicleType _jenisLain = VehicleType.motor;
  final Map<VehicleType, List<ServicePackage>> _paketPerJenis = {};
  ServicePackage? _paket;
  String _catatan = '';
  Uint8List? _foto;

  bool _menghitungJarak = false;
  double? _jarakKm;
  bool _jarakGagal = false;
  int _nomorJarak = 0;

  LatLng get lokasi => _lokasi;
  String? get alamat => _alamat;
  bool get memuat => _memuat;
  String? get galatMuat => _galatMuat;
  List<Vehicle> get garasi => _garasi;

  /// Null = "Kendaraan lain" (tidak dari Garasi).
  Vehicle? get kendaraanDipilih => _kendaraanDipilih;
  VehicleType get jenisLain => _jenisLain;
  VehicleType get jenisKendaraan => _kendaraanDipilih?.type ?? _jenisLain;
  List<ServicePackage> get daftarPaket =>
      _paketPerJenis[jenisKendaraan] ?? const [];
  ServicePackage? get paket => _paket;
  String get catatan => _catatan;
  Uint8List? get foto => _foto;
  bool get menghitungJarak => _menghitungJarak;
  bool get jarakGagal => _jarakGagal;

  /// Null bila belum memilih kendala.
  EstimasiDarurat? get estimasi {
    final p = _paket;
    if (p == null) return null;
    return EstimasiDarurat(
      hargaPaket: p.basePrice,
      tarifPerKm: p.pricePerKm,
      jarakKm: _jarakKm,
    );
  }

  bool get siapDikirim => _paket != null && !_menghitungJarak;

  Future<void> muat() async {
    // Pemanggilan pertama terjadi saat provider dibuat (di tengah build),
    // jadi hanya beri tahu pendengar saat memuat ulang ("Coba Lagi").
    if (!_memuat || _galatMuat != null) {
      _memuat = true;
      _galatMuat = null;
      notifyListeners();
    }
    try {
      _garasi = await _kendaraan.milikSaya();
      _kendaraanDipilih = _garasi.isEmpty ? null : _garasi.first;
      await _pastikanPaket(jenisKendaraan);
    } catch (e) {
      _galatMuat = pesanError(e);
    } finally {
      _memuat = false;
      notifyListeners();
    }
  }

  Future<void> pilihKendaraan(Vehicle? kendaraan) =>
      _gantiKendaraan(() => _kendaraanDipilih = kendaraan);

  Future<void> pilihJenisLain(VehicleType jenis) => _gantiKendaraan(() {
    _kendaraanDipilih = null;
    _jenisLain = jenis;
  });

  /// Tombol Motor/Mobil: pakai kendaraan pertama jenis itu di Garasi bila
  /// ada, selain itu "Kendaraan lain" dengan jenis tersebut.
  Future<void> pilihJenis(VehicleType jenis) {
    if (jenis == jenisKendaraan) return Future.value();
    final diGarasi = _garasi.where((k) => k.type == jenis);
    if (diGarasi.isNotEmpty) return pilihKendaraan(diGarasi.first);
    return pilihJenisLain(jenis);
  }

  /// Kendaraan di Garasi yang jenisnya sedang dipilih.
  List<Vehicle> get garasiSejenis =>
      _garasi.where((k) => k.type == jenisKendaraan).toList();

  /// Lokasi kejadian diubah dari form: hitung ulang jarak ke mitra.
  Future<void> ubahLokasi(LatLng titik, {String? alamat}) async {
    _lokasi = titik;
    _alamat = alamat;
    final p = _paket;
    if (p != null) return pilihPaket(p);
    notifyListeners();
  }

  Future<void> _gantiKendaraan(VoidCallback ubah) async {
    final jenisLama = jenisKendaraan;
    ubah();
    if (jenisKendaraan != jenisLama) {
      // Paket berbeda per jenis kendaraan: pilih ulang kendala yang namanya sama.
      final namaLama = _paket?.namaKendala;
      _paket = null;
      _jarakKm = null;
      notifyListeners();
      try {
        await _pastikanPaket(jenisKendaraan);
      } catch (e) {
        _galatMuat = pesanError(e);
      }
      final sama = daftarPaket.where((p) => p.namaKendala == namaLama);
      if (sama.isNotEmpty) await pilihPaket(sama.first);
    }
    notifyListeners();
  }

  Future<void> _pastikanPaket(VehicleType jenis) async {
    if (_paketPerJenis.containsKey(jenis)) return;
    _paketPerJenis[jenis] = await _katalog.paket(ServiceType.emergency, jenis);
  }

  /// Memilih kendala lalu menghitung biaya jarak ke mitra terdekat.
  Future<void> pilihPaket(ServicePackage paket) async {
    _paket = paket;
    final nomor = ++_nomorJarak;
    _menghitungJarak = true;
    _jarakGagal = false;
    notifyListeners();
    try {
      final jarak = await _pesanan.jarakMitraTerdekat(
        _lokasi,
        paket.vehicleType,
        paket.id,
      );
      if (nomor != _nomorJarak) return;
      _jarakKm = jarak;
    } catch (_) {
      if (nomor != _nomorJarak) return;
      _jarakKm = null;
      _jarakGagal = true;
    }
    _menghitungJarak = false;
    notifyListeners();
  }

  void ubahCatatan(String teks) => _catatan = teks;

  void pasangFoto(Uint8List? foto) {
    _foto = foto;
    notifyListeners();
  }

  /// Isian siap dikirim. Null bila kendala belum dipilih.
  PermintaanDarurat? permintaan() {
    final p = _paket;
    final e = estimasi;
    if (p == null || e == null) return null;
    final teks = _catatan.trim();
    return PermintaanDarurat(
      lokasi: _lokasi,
      alamat: _alamat,
      kendaraan: _kendaraanDipilih,
      jenisKendaraan: jenisKendaraan,
      paket: p,
      catatan: teks.isEmpty ? null : teks,
      foto: _foto,
      estimasi: e,
    );
  }
}
