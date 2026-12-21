import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/permintaan_darurat.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/services/catalog_service.dart';
import 'package:montirgo/services/order_service.dart';
import 'package:montirgo/services/vehicle_service.dart';

import 'package:montirgo/models/profile.dart';
import 'package:montirgo/services/auth_service.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/services/profile_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pengganti AuthService di tes: akun disimpan di memori, tanpa internet.
class FakeAuthService implements AuthService {
  FakeAuthService({this.userIdAwal});

  /// Akun yang bisa dipakai masuk: email → (kata sandi, id pengguna).
  final Map<String, (String, String)> akun = {};
  final String? userIdAwal;
  final _sesi = StreamController<String?>.broadcast();
  late String? _userId = userIdAwal;

  /// Isian terakhir yang dikirim ke daftar().
  Map<String, Object?>? daftarTerakhir;

  /// Nilai kembalian daftar(): true = langsung masuk.
  bool daftarLangsungMasuk = true;

  @override
  String? get userIdSaatIni => _userId;

  @override
  Stream<String?> get perubahanSesi => _sesi.stream;

  @override
  Future<void> masuk({required String email, required String kataSandi}) async {
    final data = akun[email.trim()];
    if (data == null || data.$1 != kataSandi) {
      throw const AuthException('Invalid login credentials', statusCode: '400');
    }
    _userId = data.$2;
    _sesi.add(_userId);
  }

  @override
  Future<bool> daftar({
    required String email,
    required String kataSandi,
    required String namaLengkap,
    required String noHp,
    required UserRole peran,
    PartnerType? tipeMitra,
  }) async {
    daftarTerakhir = {
      'email': email,
      'nama': namaLengkap,
      'noHp': noHp,
      'peran': peran,
      'tipeMitra': tipeMitra,
    };
    return daftarLangsungMasuk;
  }

  @override
  Future<void> keluar() async {
    _userId = null;
    _sesi.add(null);
  }
}

/// Pengganti ProfileService: profil disimpan di memori.
class FakeProfileService implements ProfileService {
  final Map<String, Profile> profil = {};

  @override
  Future<Profile> ambil(String userId) async {
    final hasil = profil[userId];
    if (hasil == null) throw StateError('profil tidak ada');
    return hasil;
  }

  @override
  Future<List<Profile>> mitraMenungguVerifikasi() async => profil.values
      .where(
        (p) => p.verificationStatus == VerificationStatus.pendingVerification,
      )
      .toList();
}

/// Pengganti LocationService: izin & posisi GPS bisa diatur dari tes.
class FakeLocationService implements LocationService {
  FakeLocationService(
    this.izin, {
    this.posisi = const LatLng(-7.7956, 110.3695),
  });

  IzinLokasi izin;

  /// Null = GPS tidak dapat sinyal (posisiSaatIni melempar error).
  LatLng? posisi;
  String? alamat = 'Jl. Malioboro, Yogyakarta';

  @override
  Future<LatLng> posisiSaatIni({Duration batas = Duration.zero}) async {
    final p = posisi;
    if (p == null) throw TimeoutException('GPS tidak dapat sinyal');
    return p;
  }

  @override
  Future<String?> alamatDari(LatLng titik) async => alamat;

  @override
  Future<IzinLokasi> cekIzin() async => izin;

  @override
  Future<IzinLokasi> mintaIzin() async => izin;

  @override
  Future<void> bukaPengaturanAplikasi() async {}

  @override
  Future<void> bukaPengaturanLokasi() async {}
}

const rina = Profile(
  id: 'u-rina',
  fullName: 'Rina Wulandari',
  role: UserRole.customer,
);
const budi = Profile(
  id: 'u-budi',
  fullName: 'Budi Santoso',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.verified,
  ratingAvg: 4.67,
);
const dedi = Profile(
  id: 'u-dedi',
  fullName: 'Dedi Kurniawan',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.pendingVerification,
);
const admin = Profile(
  id: 'u-admin',
  fullName: 'Admin MontirGo',
  role: UserRole.admin,
);

ServicePackage paketDarurat(
  String id,
  String nama,
  VehicleType jenis,
  int harga,
) => ServicePackage(
  id: id,
  serviceType: ServiceType.emergency,
  vehicleType: jenis,
  name: '$nama (${jenis.name})',
  basePrice: harga,
  pricePerKm: 3000,
);

/// Katalog Darurat sesuai seed.
class FakeCatalogService implements CatalogService {
  final paketPerJenis = <VehicleType, List<ServicePackage>>{
    VehicleType.motor: [
      paketDarurat('p-ban-m', 'Ban bocor', VehicleType.motor, 25000),
      paketDarurat('p-aki-m', 'Aki soak', VehicleType.motor, 40000),
      paketDarurat('p-mogok-m', 'Mogok/mesin mati', VehicleType.motor, 50000),
    ],
    VehicleType.mobil: [
      paketDarurat('p-ban-c', 'Ban bocor', VehicleType.mobil, 50000),
      paketDarurat('p-aki-c', 'Aki soak', VehicleType.mobil, 75000),
      paketDarurat('p-mogok-c', 'Mogok/mesin mati', VehicleType.mobil, 100000),
    ],
  };

  @override
  Future<List<ServicePackage>> paket(
    ServiceType layanan,
    VehicleType kendaraan,
  ) async => paketPerJenis[kendaraan] ?? const [];
}

class FakeVehicleService implements VehicleService {
  List<Vehicle> kendaraan = const [
    Vehicle(
      id: 'v-beat',
      type: VehicleType.motor,
      brand: 'Honda',
      model: 'Beat',
      plateNumber: 'AB 1234 XY',
      isPrimary: true,
    ),
  ];

  @override
  Future<List<Vehicle>> milikSaya() async => kendaraan;
}

/// Pengganti OrderService: menyimpan pesanan di memori dan meniru aturan
/// database (status searching, batas 3 menit, alasan batal).
class FakeOrderService implements OrderService {
  final pesanan = <String, Order>{};
  final _aliran = StreamController<Order>.broadcast();
  final dibuat = <PermintaanDarurat>[];
  double? jarakMitra = 1.2;
  int _nomor = 0;

  /// Pesanan selesai terakhir untuk Riwayat Terakhir di Beranda.
  Order? riwayat;

  @override
  Future<Order?> riwayatTerakhir() async => riwayat;

  Order _baru({
    required String customerId,
    required String packageId,
    required LatLng lokasi,
    String? alamat,
    String? kendala,
    int? harga,
    String? namaPaket,
    VehicleType? jenis,
  }) {
    final o = Order(
      id: 'o-${++_nomor}',
      customerId: customerId,
      serviceType: ServiceType.emergency,
      packageId: packageId,
      status: OrderStatus.searching,
      pickupLat: lokasi.latitude,
      pickupLng: lokasi.longitude,
      pickupAddress: alamat,
      issueCategory: kendala,
      estimatedPrice: harga,
      searchExpiresAt: clock.now().add(const Duration(minutes: 3)),
      createdAt: clock.now(),
      namaPaket: namaPaket,
      jenisKendaraan: jenis,
    );
    pesanan[o.id] = o;
    return o;
  }

  @override
  Future<HasilPesan> buatDarurat(
    PermintaanDarurat p, {
    required String customerId,
  }) async {
    dibuat.add(p);
    return HasilPesan(
      _baru(
        customerId: customerId,
        packageId: p.paket.id,
        lokasi: p.lokasi,
        alamat: p.alamat,
        kendala: p.paket.namaKendala,
        harga: p.estimasi.total,
        namaPaket: p.paket.name,
        jenis: p.paket.vehicleType,
      ),
    );
  }

  @override
  Future<HasilPesan> pesanUlang(Order lama, {Uint8List? foto}) async =>
      HasilPesan(
        _baru(
          customerId: lama.customerId,
          packageId: lama.packageId,
          lokasi: LatLng(lama.pickupLat, lama.pickupLng),
          alamat: lama.pickupAddress,
          kendala: lama.issueCategory,
          harga: lama.estimatedPrice,
          namaPaket: lama.namaPaket,
          jenis: lama.jenisKendaraan,
        ),
      );

  /// Meniru mitra menerima pesanan (dikirim lewat aliran realtime).
  void terimaOlehMitra(String id) => _ubah(id, OrderStatus.accepted);

  void _ubah(
    String id,
    OrderStatus status, [
    CancelReason? alasan,
    String? catatan,
  ]) {
    final o = pesanan[id]!;
    final baru = Order(
      id: o.id,
      customerId: o.customerId,
      partnerId: status == OrderStatus.accepted ? 'u-budi' : null,
      serviceType: o.serviceType,
      packageId: o.packageId,
      status: status,
      pickupLat: o.pickupLat,
      pickupLng: o.pickupLng,
      pickupAddress: o.pickupAddress,
      issueCategory: o.issueCategory,
      estimatedPrice: o.estimatedPrice,
      searchExpiresAt: o.searchExpiresAt,
      cancelReason: alasan,
      cancelNote: catatan,
      createdAt: o.createdAt,
    );
    pesanan[id] = baru;
    _aliran.add(baru);
  }

  @override
  Stream<Order> pantau(String orderId) =>
      _aliran.stream.where((o) => o.id == orderId);

  @override
  Future<Order> ambil(String orderId) async => pesanan[orderId]!;

  @override
  Future<Order?> aktifTerbaru() async {
    final aktif = pesanan.values.where((o) => o.status.aktif).toList();
    return aktif.isEmpty ? null : aktif.last;
  }

  @override
  Future<Order> batalkan(String orderId, {String? catatan}) async {
    final o = pesanan[orderId]!;
    final habis = !o.searchExpiresAt!.isAfter(clock.now());
    if (habis) {
      _ubah(orderId, OrderStatus.cancelled, CancelReason.noPartner, catatan);
    } else {
      if (catatan == null || catatan.trim().isEmpty) {
        throw const PostgrestException(
          message: 'Tulis alasan pembatalan.',
          code: '22023',
        );
      }
      _ubah(orderId, OrderStatus.cancelled, CancelReason.customer, catatan);
    }
    return pesanan[orderId]!;
  }

  @override
  Future<double?> jarakMitraTerdekat(
    LatLng lokasi,
    VehicleType kendaraan,
    String paketId,
  ) async => jarakMitra;

  @override
  Future<int> pindahkanMitraDemo(LatLng lokasi) async => 0;
}
