// ignore_for_file: prefer_initializing_formals

import 'package:flutter/foundation.dart';

import '../core/pesan_error.dart';
import '../models/profile.dart';
import '../models/service_package.dart';
import '../models/vehicle.dart';
import '../services/catalog_service.dart';
import '../services/mitra_service.dart';

/// Satu layanan di layar 41, mis. "Ganti oli", dengan paket motor dan mobil
/// digabung. Di katalog keduanya baris terpisah.
class LayananKatalog {
  LayananKatalog(this.jenis, this.nama);

  final ServiceType jenis;
  final String nama;
  final paket = <VehicleType, ServicePackage>{};

  String get kunci => '${jenis.name}/$nama';
  bool get ringan => paket.values.every((p) => p.isLight);
}

/// Layanan & Tarif (41): mitra memilih layanan, jenis kendaraan, dan radius
/// kerja. Tarifnya hanya dibaca karena ditetapkan platform.
class LayananMitraProvider extends ChangeNotifier {
  LayananMitraProvider({
    required CatalogService katalog,
    required MitraService mitra,
    required Profile profil,
  }) : _katalog = katalog,
       _mitra = mitra,
       _profil = profil,
       _radius = profil.serviceRadiusKm,
       _kendaraan = {...profil.vehicleTypes};

  final CatalogService _katalog;
  final MitraService _mitra;
  Profile _profil;

  List<LayananKatalog> _layanan = const [];
  Set<String> _aktif = {}; // kunci layanan yang menyala
  final Set<VehicleType> _kendaraan;
  int _radius;

  /// Layanan yang tersimpan. Null = belum pernah memilih.
  Set<String>? _aktifTersimpan;

  bool _memuat = true;
  bool _menyimpan = false;
  bool _dibuang = false;
  String? _galatMuat;

  Profile get profil => _profil;
  bool get memuat => _memuat;
  bool get menyimpan => _menyimpan;
  String? get galatMuat => _galatMuat;
  int get radius => _radius;
  Set<VehicleType> get kendaraan => _kendaraan;

  /// Mitra derek hanya punya satu layanan, jadi tidak ada yang dipilih.
  bool get derek => _profil.partnerType == PartnerType.towing;

  /// Layanan untuk kendaraan yang dipilih (semua bila belum ada yang dipilih).
  List<LayananKatalog> get layanan => [
    for (final l in _layanan)
      if (_kendaraan.isEmpty || l.paket.keys.any(_kendaraan.contains)) l,
  ];

  bool menyala(LayananKatalog l) =>
      derek || (!terkunci(l) && _aktif.contains(l.kunci));

  /// Selama masa percobaan database hanya menerima layanan ringan.
  bool terkunci(LayananKatalog l) => _profil.isProbation && !derek && !l.ringan;

  /// Paket katalog yang akan disimpan.
  Set<String> get paketDipilih => {
    for (final l in layanan)
      if (menyala(l))
        for (final p in l.paket.values)
          if (_kendaraan.contains(p.vehicleType)) p.id,
  };

  /// Paket pertama yang menyala, untuk contoh hitungan pendapatan.
  ServicePackage? get contoh {
    final dipilih = paketDipilih;
    return layanan
        .expand((l) => l.paket.values)
        .where((p) => dipilih.contains(p.id))
        .firstOrNull;
  }

  bool get berubah {
    if (_memuat || _galatMuat != null) return false;
    final tersimpan = _aktifTersimpan;
    return tersimpan == null ||
        !setEquals(tersimpan, _aktif) ||
        !setEquals(_profil.vehicleTypes, _kendaraan) ||
        _profil.serviceRadiusKm != _radius;
  }

  /// Alasan belum bisa disimpan, atau null bila pilihannya lengkap.
  String? get kurang {
    if (_kendaraan.isEmpty) return 'Pilih minimal satu jenis kendaraan.';
    if (paketDipilih.isEmpty) return 'Pilih minimal satu layanan.';
    return null;
  }

  Future<void> muat() async {
    _memuat = true;
    _galatMuat = null;
    notifyListeners();
    try {
      final hasil = await Future.wait([
        _katalog.semuaPaket(),
        _mitra.layananSaya(_profil.id),
      ]);
      _susun(hasil[0] as List<ServicePackage>, hasil[1] as Set<String>);
    } catch (e) {
      _galatMuat = pesanError(e);
    }
    _memuat = false;
    if (!_dibuang) notifyListeners();
  }

  void _susun(List<ServicePackage> paket, Set<String> tersimpan) {
    final susunan = <String, LayananKatalog>{};
    for (final p in paket) {
      if ((p.serviceType == ServiceType.towing) != derek) continue;
      final baru = LayananKatalog(
        p.serviceType,
        derek ? 'Derek' : p.namaKendala,
      );
      susunan.putIfAbsent(baru.kunci, () => baru).paket[p.vehicleType] = p;
    }
    _layanan = susunan.values.toList();
    if (tersimpan.isEmpty && !derek) {
      // Belum pernah memilih: selama ini semua order masuk ditampilkan, jadi
      // semuanya menyala dan mitra tinggal menyimpan.
      _aktif = {
        for (final l in _layanan)
          if (!terkunci(l)) l.kunci,
      };
      _aktifTersimpan = null;
    } else {
      _aktif = {
        for (final l in _layanan)
          if (l.paket.values.any((p) => tersimpan.contains(p.id))) l.kunci,
      };
      _aktifTersimpan = {..._aktif};
    }
  }

  void ubahLayanan(LayananKatalog l, bool nyala) {
    if (terkunci(l)) return;
    nyala ? _aktif.add(l.kunci) : _aktif.remove(l.kunci);
    notifyListeners();
  }

  void ubahKendaraan(VehicleType jenis) {
    if (!_kendaraan.remove(jenis)) _kendaraan.add(jenis);
    notifyListeners();
  }

  void ubahRadius(int km) {
    if (km == _radius) return;
    _radius = km;
    notifyListeners();
  }

  /// Mengembalikan pesan error, atau null bila tersimpan.
  Future<String?> simpan() async {
    final paket = paketDipilih;
    // Urutan tetap (motor, mobil), bukan urutan mengetuk.
    final kendaraan = VehicleType.values.where(_kendaraan.contains).toSet();
    final radius = _radius;
    _menyimpan = true;
    notifyListeners();
    try {
      await _mitra.simpanLayanan(
        _profil.id,
        paket: paket,
        radiusKm: radius,
        kendaraan: kendaraan,
      );
      _profil = _profil.denganLayanan(radiusKm: radius, kendaraan: kendaraan);
      _aktifTersimpan = {..._aktif};
      return null;
    } catch (e) {
      return pesanError(e);
    } finally {
      _menyimpan = false;
      if (!_dibuang) notifyListeners();
    }
  }

  @override
  void dispose() {
    _dibuang = true;
    super.dispose();
  }
}
