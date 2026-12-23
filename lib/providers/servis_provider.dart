// Field privat diisi dari parameter bernama publik (bukan this._x).
// ignore_for_file: prefer_initializing_formals

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../core/estimasi.dart';
import '../core/pesan_error.dart';
import '../models/mitra_favorit.dart';
import '../models/mitra_terdekat.dart';
import '../models/order.dart';
import '../models/permintaan_servis.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';
import '../services/catalog_service.dart';
import '../services/order_service.dart';
import '../services/vehicle_service.dart';

/// Isian Servis Berkala dari layar 45 → 40 → 14. Satu provider untuk seluruh
/// alur, jadi tombol kembali tidak pernah menghapus isian.
class ServisProvider extends ChangeNotifier {
  ServisProvider({
    required CatalogService katalog,
    required VehicleService kendaraan,
    required OrderService pesanan,
    required LatLng lokasi,
    String? alamat,
    String? idKendaraan,
    String? idPaket,
    this.mitraDiminta,
  }) : _katalog = katalog,
       _layananKendaraan = kendaraan,
       _pesanan = pesanan,
       _lokasi = lokasi,
       _alamat = alamat,
       _idKendaraanAwal = idKendaraan,
       _idPaketAwal = idPaket;

  /// Mengisi ulang dari pesanan lama ("Pilih Mitra Lain" dan "Pesan Lagi").
  /// Mitra yang baru saja menolak tidak ditawarkan lagi.
  ServisProvider.dariPesanan({
    required CatalogService katalog,
    required VehicleService kendaraan,
    required OrderService pesanan,
    required Order lama,
  }) : _katalog = katalog,
       _layananKendaraan = kendaraan,
       _pesanan = pesanan,
       _lokasi = LatLng(lama.pickupLat, lama.pickupLng),
       _alamat = lama.pickupAddress,
       _idKendaraanAwal = lama.vehicleId,
       _idPaketAwal = lama.packageId,
       _jadwalAwal = lama.scheduledAt,
       mitraDiminta = null,
       _mitraDilewati =
           lama.cancelReason == CancelReason.partnerDeclined ||
               lama.cancelReason == CancelReason.noPartner
           ? lama.partnerId
           : null;

  /// Jam mulai servis yang ditawarkan (Stitch 40).
  static const jamServis = [8, 10, 13, 15, 17];

  /// Mitra punya 2 jam untuk menjawab, jadi jadwal paling cepat 2 jam lagi.
  static const _jedaMinimal = Duration(hours: 2);
  static const _jumlahHari = 7;

  final CatalogService _katalog;
  final VehicleService _layananKendaraan;
  final OrderService _pesanan;
  LatLng _lokasi;
  String? _alamat;
  final String? _idKendaraanAwal;
  final String? _idPaketAwal;
  DateTime? _jadwalAwal;
  String? _mitraDilewati;

  /// Mitra yang dipilih dari daftar Mitra Favorit; tampil teratas di layar 14.
  final MitraFavorit? mitraDiminta;

  bool _memuat = true;
  String? _galatMuat;
  List<Vehicle> _garasi = const [];
  Vehicle? _kendaraan;
  final Map<VehicleType, List<ServicePackage>> _paketPerJenis = {};
  ServicePackage? _paket;
  DateTime? _tanggal;
  int? _jam;

  bool _memuatMitra = false;
  String? _galatMitra;
  List<MitraTerdekat> _mitra = const [];
  int _nomorMitra = 0;

  LatLng get lokasi => _lokasi;
  String? get alamat => _alamat;
  bool get memuat => _memuat;
  String? get galatMuat => _galatMuat;
  List<Vehicle> get garasi => _garasi;
  Vehicle? get kendaraan => _kendaraan;
  List<ServicePackage> get daftarPaket =>
      _paketPerJenis[_kendaraan?.type] ?? const [];
  ServicePackage? get paket => _paket;

  /// Tanggal terpilih (jam 00.00 waktu HP).
  DateTime? get tanggal => _tanggal;
  int? get jam => _jam;
  bool get memuatMitra => _memuatMitra;
  String? get galatMitra => _galatMitra;
  List<MitraTerdekat> get mitra => _mitra;

  /// Harga termurah untuk kendaraan ini, untuk "Harga mulai …" di layar 45.
  int? get hargaMulai => daftarPaket.isEmpty
      ? null
      : daftarPaket.map((p) => p.basePrice).reduce((a, b) => a < b ? a : b);

  int? get estimasi =>
      _paket == null ? null : estimasiServisBerkala(_paket!.basePrice);

  /// Tujuh hari ke depan yang masih punya jam kosong.
  List<DateTime> get daftarTanggal {
    final n = clock.now();
    return [
      for (var i = 0; i <= _jumlahHari; i++)
        DateTime(n.year, n.month, n.day + i),
    ].where((t) => jamTersedia(t).isNotEmpty).take(_jumlahHari).toList();
  }

  /// Jam yang masih bisa dipesan pada [tanggal].
  List<int> jamTersedia(DateTime tanggal) {
    final batas = clock.now().add(_jedaMinimal);
    return [
      for (final j in jamServis)
        if (!_padaJam(tanggal, j).isBefore(batas)) j,
    ];
  }

  static DateTime _padaJam(DateTime t, int jam) =>
      DateTime(t.year, t.month, t.day, jam);

  /// Null bila belum lengkap, atau jamnya sudah tidak bisa dipesan lagi
  /// (mis. form dibiarkan terbuka lama).
  DateTime? get jadwal {
    final t = _tanggal, j = _jam;
    if (t == null || j == null || !jamTersedia(t).contains(j)) return null;
    return _padaJam(t, j);
  }

  bool get siapPilihMitra =>
      _kendaraan != null && _paket != null && jadwal != null;

  Future<void> muat() async {
    // Pemanggilan pertama terjadi saat provider dibuat (di tengah build).
    if (!_memuat || _galatMuat != null) {
      _memuat = true;
      _galatMuat = null;
      notifyListeners();
    }
    try {
      _garasi = await _layananKendaraan.milikSaya();
      final idDipilih = _kendaraan?.id ?? _idKendaraanAwal;
      _kendaraan =
          _garasi.where((v) => v.id == idDipilih).firstOrNull ??
          _garasi.firstOrNull;
      await _pastikanPaket();
      _paket ??= daftarPaket.where((p) => p.id == _idPaketAwal).firstOrNull;
      _pakaiJadwalAwal();
    } catch (e) {
      _galatMuat = pesanError(e);
    } finally {
      _memuat = false;
      notifyListeners();
    }
  }

  void _pakaiJadwalAwal() {
    final awal = _jadwalAwal;
    _jadwalAwal = null;
    if (awal == null) return;
    final tanggal = DateTime(awal.year, awal.month, awal.day);
    if (!daftarTanggal.contains(tanggal)) return;
    _tanggal = tanggal;
    if (jamTersedia(tanggal).contains(awal.hour)) _jam = awal.hour;
  }

  Future<void> _pastikanPaket() async {
    final jenis = _kendaraan?.type;
    if (jenis == null || _paketPerJenis.containsKey(jenis)) return;
    _paketPerJenis[jenis] = await _katalog.paket(ServiceType.routine, jenis);
  }

  Future<void> pilihKendaraan(Vehicle kendaraan) async {
    final jenisLama = _kendaraan?.type;
    _kendaraan = kendaraan;
    if (kendaraan.type != jenisLama) {
      // Harga paket berbeda per jenis: pilih ulang paket yang namanya sama.
      final namaLama = _paket?.namaKendala;
      _paket = null;
      notifyListeners();
      try {
        await _pastikanPaket();
        _galatMuat = null;
      } catch (e) {
        _galatMuat = pesanError(e);
      }
      if (_kendaraan?.id != kendaraan.id) return; // sudah diganti lagi
      _paket = daftarPaket.where((p) => p.namaKendala == namaLama).firstOrNull;
    }
    notifyListeners();
  }

  /// Kendaraan baru dari layar 39: masuk daftar dan langsung terpilih.
  Future<void> kendaraanDitambah(Vehicle baru) {
    _garasi = [..._garasi.where((v) => v.id != baru.id), baru];
    return pilihKendaraan(baru);
  }

  void pilihPaket(ServicePackage paket) {
    _paket = paket;
    notifyListeners();
  }

  void pilihTanggal(DateTime tanggal) {
    _tanggal = tanggal;
    if (_jam != null && !jamTersedia(tanggal).contains(_jam)) _jam = null;
    notifyListeners();
  }

  void pilihJam(int jam) {
    _jam = jam;
    notifyListeners();
  }

  void ubahLokasi(LatLng titik, {String? alamat}) {
    _lokasi = titik;
    _alamat = alamat;
    notifyListeners();
  }

  /// Mitra online di sekitar lokasi yang mengerjakan paket terpilih.
  Future<void> muatMitra() async {
    final p = _paket;
    if (p == null) return;
    final nomor = ++_nomorMitra;
    _memuatMitra = true;
    _galatMitra = null;
    notifyListeners();
    try {
      final hasil = await _pesanan.mitraTerdekat(_lokasi, p.vehicleType, p.id);
      if (nomor != _nomorMitra) return;
      _mitra = hasil.where((m) => m.id != _mitraDilewati).toList();
    } catch (e) {
      if (nomor != _nomorMitra) return;
      _mitra = const [];
      _galatMitra = pesanError(e);
    }
    _memuatMitra = false;
    notifyListeners();
  }

  /// Isian siap dikirim ke [mitra]. Null bila belum lengkap.
  PermintaanServis? permintaan(MitraTerdekat mitra) {
    final k = _kendaraan, p = _paket, j = jadwal, e = estimasi;
    if (k == null || p == null || j == null || e == null) return null;
    return PermintaanServis(
      lokasi: _lokasi,
      alamat: _alamat,
      kendaraan: k,
      paket: p,
      jadwal: j,
      mitra: mitra,
      estimasi: e,
    );
  }
}
