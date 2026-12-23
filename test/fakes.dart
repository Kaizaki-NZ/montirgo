import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:latlong2/latlong.dart';
import 'package:montirgo/models/alamat_tersimpan.dart';
import 'package:montirgo/models/catatan_servis.dart';
import 'package:montirgo/models/dealer.dart';
import 'package:montirgo/models/kontak_darurat.dart';
import 'package:montirgo/models/mitra_favorit.dart';
import 'package:montirgo/models/mitra_terdekat.dart';
import 'package:montirgo/models/order.dart';
import 'package:montirgo/models/pengajuan_mitra.dart';
import 'package:montirgo/models/permintaan_darurat.dart';
import 'package:montirgo/models/permintaan_derek.dart';
import 'package:montirgo/models/permintaan_servis.dart';
import 'package:montirgo/models/pesan.dart';
import 'package:montirgo/models/service_package.dart';
import 'package:montirgo/models/vehicle.dart';
import 'package:montirgo/services/bagikan_service.dart';
import 'package:montirgo/services/catalog_service.dart';
import 'package:montirgo/services/chat_service.dart';
import 'package:montirgo/services/dealer_service.dart';
import 'package:montirgo/services/data_pribadi_service.dart';
import 'package:montirgo/services/favorit_service.dart';
import 'package:montirgo/services/mitra_service.dart';
import 'package:montirgo/services/notification_service.dart';
import 'package:montirgo/services/order_service.dart';
import 'package:montirgo/services/pendaftaran_service.dart';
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

  final _pemulihan = StreamController<void>.broadcast();
  final tautanSandi = <String>[];
  String? sandiBaru;

  /// Alasan server menolak hapus akun, null = boleh.
  String? halanganHapus;
  bool akunDihapus = false;

  @override
  Stream<void> get pemulihanSandi => _pemulihan.stream;

  /// Meniru pengguna membuka tautan "Lupa kata sandi" dari email.
  void bukaTautanSandi(String userId) {
    _userId = userId;
    _sesi.add(userId);
    _pemulihan.add(null);
  }

  void tautanGagal(Object error) => _sesi.addError(error);

  @override
  Future<void> kirimTautanSandi(String email) async =>
      tautanSandi.add(email.trim());

  @override
  Future<void> gantiSandi(String baru) async => sandiBaru = baru;

  @override
  Future<void> hapusAkun() async {
    if (halanganHapus case final alasan?) {
      throw PostgrestException(message: alasan, code: '22023');
    }
    akunDihapus = true;
    await keluar();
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
const budiOnline = Profile(
  id: 'u-budi',
  fullName: 'Budi Santoso',
  role: UserRole.partner,
  partnerType: PartnerType.montir,
  verificationStatus: VerificationStatus.verified,
  ratingAvg: 4.67,
  isOnline: true,
);
const agus = Profile(
  id: 'u-agus',
  fullName: 'Agus Pratama',
  role: UserRole.partner,
  partnerType: PartnerType.towing,
  verificationStatus: VerificationStatus.verified,
  isOnline: true,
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

  final paketServis = <VehicleType, List<ServicePackage>>{
    VehicleType.motor: const [
      ServicePackage(
        id: 'p-oli-m',
        serviceType: ServiceType.routine,
        vehicleType: VehicleType.motor,
        name: 'Ganti oli (motor)',
        description: 'Ganti oli mesin, cek rem & rantai',
        basePrice: 60000,
        pricePerKm: 0,
        intervalKm: 2000,
      ),
      ServicePackage(
        id: 'p-servis-m',
        serviceType: ServiceType.routine,
        vehicleType: VehicleType.motor,
        name: 'Servis berkala (motor)',
        description: 'Servis rutin lengkap',
        basePrice: 90000,
        pricePerKm: 0,
        intervalKm: 4000,
      ),
    ],
    VehicleType.mobil: const [
      ServicePackage(
        id: 'p-oli-c',
        serviceType: ServiceType.routine,
        vehicleType: VehicleType.mobil,
        name: 'Ganti oli (mobil)',
        description: 'Ganti oli mesin & filter oli',
        basePrice: 150000,
        pricePerKm: 0,
        intervalKm: 5000,
      ),
    ],
  };

  @override
  Future<List<ServicePackage>> paket(
    ServiceType layanan,
    VehicleType kendaraan,
  ) async => switch (layanan) {
    ServiceType.routine => paketServis[kendaraan] ?? const [],
    ServiceType.emergency => paketPerJenis[kendaraan] ?? const [],
    ServiceType.towing => [
      ServicePackage(
        id: 'p-derek-${kendaraan.name}',
        serviceType: ServiceType.towing,
        vehicleType: kendaraan,
        name: 'Derek ${kendaraan.name}',
        basePrice: 150000,
        pricePerKm: 15000,
      ),
    ],
  };

  bool gagalMuat = false;

  @override
  Future<List<ServicePackage>> semuaPaket() async {
    if (gagalMuat) throw const SocketException('offline');
    return [
      for (final layanan in ServiceType.values)
        for (final jenis in VehicleType.values) ...await paket(layanan, jenis),
    ];
  }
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

  /// Odometer servis terakhir per kendaraan.
  Map<String, int> odometer = const {};

  /// Servis terakhir per kendaraan (maintenance_reminders).
  Map<String, List<CatatanServis>> catatan = {};
  bool gagalCatatan = false;

  /// Id yang benar-benar dihapus (setelah masa "Urungkan" lewat).
  final dihapus = <String>[];
  bool gagalHapus = false;
  DataKendaraan? dataTerakhir;
  int _nomor = 0;

  @override
  Future<List<Vehicle>> milikSaya() async => [
    ...kendaraan.where((v) => v.isPrimary).map(_lengkap),
    ...kendaraan.where((v) => !v.isPrimary).map(_lengkap),
  ];

  @override
  Future<Vehicle> tambah(DataKendaraan data) async {
    final baru = _dari('v-baru-${++_nomor}', data);
    kendaraan = [..._lepasUtama(data.isPrimary), baru];
    return baru;
  }

  @override
  Future<Vehicle> ubah(String id, DataKendaraan data) async {
    final baru = _dari(id, data);
    kendaraan = [
      for (final v in _lepasUtama(data.isPrimary)) v.id == id ? baru : v,
    ];
    return baru;
  }

  @override
  Future<void> hapus(String id) async {
    if (gagalHapus) throw const PostgrestException(message: 'gagal');
    dihapus.add(id);
    kendaraan = kendaraan.where((v) => v.id != id).toList();
  }

  Vehicle _lengkap(Vehicle v) => Vehicle(
    id: v.id,
    type: v.type,
    brand: v.brand,
    model: v.model,
    plateNumber: v.plateNumber,
    year: v.year,
    isPrimary: v.isPrimary,
    freeServiceTotal: v.freeServiceTotal,
    freeServiceUsed: v.freeServiceUsed,
    freeServiceMaxKm: v.freeServiceMaxKm,
    odometerTerakhir: [
      ?odometer[v.id],
      for (final c in catatan[v.id] ?? const <CatatanServis>[]) c.km,
    ].fold<int?>(null, (a, n) => a == null || n > a ? n : a),
    catatanServis: catatan[v.id] ?? const [],
  );

  /// Meniru set_last_service: catatan dari servis selesai tidak ditimpa.
  @override
  Future<void> simpanServisTerakhir(
    String kendaraanId, {
    required int? km,
    DateTime? tanggal,
    String? paketId,
  }) async {
    if (gagalCatatan) throw const SocketException('offline');
    final jenis = kendaraan.firstWhere((v) => v.id == kendaraanId).type;
    final paket = (FakeCatalogService().paketServis[jenis] ?? const []).where(
      (p) => paketId == null || p.id == paketId,
    );
    final lama = catatan[kendaraanId] ?? const <CatatanServis>[];
    bool diganti(String id) =>
        paket.any((p) => p.id == id) &&
        lama.every((c) => c.paketId != id || c.diisiSendiri);
    catatan = {
      ...catatan,
      kendaraanId: [
        ...lama.where((c) => !diganti(c.paketId)),
        if (km != null)
          for (final p in paket)
            if (diganti(p.id))
              CatatanServis(
                paketId: p.id,
                namaPaket: p.namaKendala,
                intervalKm: p.intervalKm!,
                km: km,
                tanggal: tanggal,
                diisiSendiri: true,
              ),
      ],
    };
  }

  Vehicle _dari(String id, DataKendaraan data) {
    dataTerakhir = data;
    return Vehicle.fromMap({...data.keMap(), 'id': id});
  }

  /// Meniru aturan database: kendaraan utama hanya satu.
  List<Vehicle> _lepasUtama(bool adaUtamaBaru) => [
    for (final v in kendaraan)
      adaUtamaBaru && v.isPrimary
          ? Vehicle(
              id: v.id,
              type: v.type,
              brand: v.brand,
              model: v.model,
              plateNumber: v.plateNumber,
              year: v.year,
              freeServiceTotal: v.freeServiceTotal,
              freeServiceUsed: v.freeServiceUsed,
              freeServiceMaxKm: v.freeServiceMaxKm,
            )
          : v,
  ];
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
    PaymentMethod metode = PaymentMethod.cash,
    double? jarakKm,
  }) {
    final o = Order(
      id: 'o-${++_nomor}',
      customerId: customerId,
      distanceKm: jarakKm,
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
      paymentMethod: metode,
      statusBayar: _statusAwal(metode),
      danaDitahan: _ditahan(metode, harga),
      relasi: RelasiOrder(namaPaket: namaPaket, jenisKendaraan: jenis),
    );
    pesanan[o.id] = o;
    return o;
  }

  // Aturan bayar di database: digital ditahan sebesar estimasi.
  static StatusBayar _statusAwal(PaymentMethod metode) =>
      metode == PaymentMethod.digital ? StatusBayar.held : StatusBayar.unpaid;
  static int? _ditahan(PaymentMethod metode, int? harga) =>
      metode == PaymentMethod.digital ? harga : null;

  static StatusBayar _statusSetelah(Order o, OrderStatus status, int? akhir) {
    final ditahan = o.statusBayar == StatusBayar.held;
    if (status == OrderStatus.cancelled && ditahan) return StatusBayar.refunded;
    if (status != OrderStatus.completed) return o.statusBayar;
    final cukup = ditahan && (akhir ?? 0) <= (o.danaDitahan ?? 0);
    return o.paymentMethod == PaymentMethod.cash || cukup
        ? StatusBayar.paid
        : o.statusBayar;
  }

  @override
  Future<HasilPesan> buatDarurat(
    PermintaanDarurat p, {
    required String customerId,
    required PaymentMethod metode,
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
        metode: metode,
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
          metode: lama.paymentMethod ?? PaymentMethod.cash,
        ),
      );

  /// Mitra online di sekitar untuk layar Pilih Mitra (terdekat dulu).
  List<MitraTerdekat> mitraSekitar = const [
    MitraTerdekat(
      id: 'u-budi',
      nama: 'Budi Santoso',
      tipe: PartnerType.montir,
      jarakKm: 1.2,
      rating: 4.67,
      jumlahUlasan: 3,
    ),
    MitraTerdekat(
      id: 'u-joko',
      nama: 'Bengkel Joko',
      tipe: PartnerType.bengkel,
      jarakKm: 2.4,
      rating: 4.9,
      jumlahUlasan: 10,
    ),
  ];
  final servisDibuat = <PermintaanServis>[];

  @override
  Future<List<MitraTerdekat>> mitraTerdekat(
    LatLng lokasi,
    VehicleType kendaraan,
    String paketId,
  ) async => mitraSekitar;

  @override
  Future<Order> buatServis(
    PermintaanServis p, {
    required String customerId,
    required PaymentMethod metode,
  }) async {
    servisDibuat.add(p);
    return tambahServis(
      jadwal: p.jadwal,
      mitraId: p.mitra.id,
      namaMitra: p.mitra.nama,
      paketId: p.paket.id,
      namaPaket: p.paket.name,
      harga: p.estimasi,
      metode: metode,
    );
  }

  /// Pesanan Servis Berkala yang menunggu jawaban mitra (batas 2 jam).
  Order tambahServis({
    required DateTime jadwal,
    String mitraId = 'u-budi',
    String namaMitra = 'Budi Santoso',
    String paketId = 'p-oli-m',
    String namaPaket = 'Ganti oli (motor)',
    int harga = 70000,
    PaymentMethod metode = PaymentMethod.cash,
  }) {
    final o = Order(
      id: 'o-${++_nomor}',
      customerId: rina.id,
      partnerId: mitraId,
      vehicleId: 'v-beat',
      serviceType: ServiceType.routine,
      packageId: paketId,
      status: OrderStatus.searching,
      pickupLat: -7.7960,
      pickupLng: 110.3700,
      pickupAddress: 'Jl. Malioboro',
      scheduledAt: jadwal,
      distanceKm: 1.2,
      estimatedPrice: harga,
      searchExpiresAt: clock.now().add(const Duration(hours: 2)),
      createdAt: clock.now(),
      paymentMethod: metode,
      statusBayar: _statusAwal(metode),
      danaDitahan: _ditahan(metode, harga),
      relasi: RelasiOrder(
        namaPaket: namaPaket,
        jenisKendaraan: VehicleType.motor,
        namaKendaraan: 'Honda Beat',
        platNomor: 'AB 1234 XY',
        namaPelanggan: rina.fullName,
        namaMitra: namaMitra,
        hpMitra: '081200000002',
      ),
    );
    pesanan[o.id] = o;
    _perubahan.add(null);
    return o;
  }

  final derekDibuat = <PermintaanDerek>[];

  @override
  Future<Order> buatDerek(
    PermintaanDerek p, {
    required String customerId,
    required PaymentMethod metode,
  }) async {
    derekDibuat.add(p);
    return tambahDerek(
      tujuan: p.tujuan,
      alamatTujuan: p.alamatTujuan,
      jarakKm: p.estimasi.jarakKm,
      harga: p.estimasi.total,
      metode: metode,
      asalOrderId: p.asalOrderId,
    );
  }

  // ---- Eskalasi ke derek --------------------------------------------------

  Order _pasangSaran(String id, SaranDerek? saran) {
    final o = pesanan[id]!;
    final baru = Order.fromMap({
      ..._keMap(o),
      'needs_towing': saran != null && saran.jawaban != JawabanDerek.ditolak,
      'towing_reason': saran?.alasan,
      'towing_lat': saran?.tujuan?.latitude,
      'towing_lng': saran?.tujuan?.longitude,
      'towing_address': saran?.alamatTujuan,
      'towing_answered_at':
          saran == null || saran.jawaban == JawabanDerek.menunggu
          ? null
          : clock.now().toUtc().toIso8601String(),
    });
    pesanan[id] = baru.lengkapiDari(o);
    _aliran.add(baru);
    return pesanan[id]!;
  }

  @override
  Future<Order> sarankanDerek(
    String orderId, {
    required String alasan,
    required LatLng tujuan,
    String? alamatTujuan,
  }) async => _pasangSaran(
    orderId,
    SaranDerek(
      alasan: alasan,
      jawaban: JawabanDerek.menunggu,
      tujuan: tujuan,
      alamatTujuan: alamatTujuan,
    ),
  );

  @override
  Future<Order> jawabDerek(String orderId, {required bool setuju}) async {
    final s = pesanan[orderId]!.saranDerek;
    if (s?.jawaban != JawabanDerek.menunggu) {
      throw const PostgrestException(
        message: 'Saran derek ini sudah tidak berlaku.',
        code: '22023',
      );
    }
    if (sebagaiMitra) return _pasangSaran(orderId, null);
    return _pasangSaran(
      orderId,
      SaranDerek(
        alasan: s!.alasan,
        jawaban: setuju ? JawabanDerek.disetujui : JawabanDerek.ditolak,
        tujuan: s.tujuan,
        alamatTujuan: s.alamatTujuan,
      ),
    );
  }

  Order _pasangHarga(String id, int? harga, String? alasan, String? status) {
    final o = pesanan[id]!;
    final baru = Order.fromMap({
      ..._keMap(o),
      'proposed_price': harga,
      'price_reason': alasan,
      'price_status': status,
    });
    pesanan[id] = baru.lengkapiDari(o);
    _aliran.add(baru);
    return pesanan[id]!;
  }

  @override
  Future<Order> ajukanHarga(
    String orderId, {
    required int harga,
    required String alasan,
  }) async => _pasangHarga(orderId, harga, alasan, 'pending');

  @override
  Future<Order> jawabHarga(String orderId, {required bool setuju}) async {
    final a = pesanan[orderId]!.ajuanHarga;
    if (a?.jawaban != JawabanHarga.menunggu) {
      throw const PostgrestException(
        message: 'Ajuan harga ini sudah tidak berlaku.',
        code: '22023',
      );
    }
    if (sebagaiMitra) return _pasangHarga(orderId, null, null, null);
    return _pasangHarga(
      orderId,
      a!.harga,
      a.alasan,
      setuju ? 'approved' : 'rejected',
    );
  }

  @override
  Future<Order?> derekLanjutan(String orderId) async => pesanan.values
      .where(
        (o) => o.asalDerekId == orderId && o.status != OrderStatus.cancelled,
      )
      .lastOrNull;

  /// Pesanan Derek terbuka (batas 3 menit), hanya untuk mitra derek.
  Order tambahDerek({
    LatLng tujuan = const LatLng(-7.7600, 110.3800),
    String? alamatTujuan = 'Bengkel Sinar Jaya Motor',
    double jarakKm = 3.1,
    int harga = 196500,
    PaymentMethod metode = PaymentMethod.cash,
    String? asalOrderId,
  }) {
    final o = Order(
      id: 'o-${++_nomor}',
      customerId: rina.id,
      vehicleId: 'v-beat',
      serviceType: ServiceType.towing,
      packageId: 'p-derek-motor',
      status: OrderStatus.searching,
      pickupLat: -7.7960,
      pickupLng: 110.3700,
      pickupAddress: 'Jl. Malioboro',
      dropoffLat: tujuan.latitude,
      dropoffLng: tujuan.longitude,
      dropoffAddress: alamatTujuan,
      asalDerekId: asalOrderId,
      distanceKm: jarakKm,
      estimatedPrice: harga,
      searchExpiresAt: clock.now().add(const Duration(minutes: 3)),
      createdAt: clock.now(),
      paymentMethod: metode,
      statusBayar: _statusAwal(metode),
      danaDitahan: _ditahan(metode, harga),
      relasi: const RelasiOrder(
        namaPaket: 'Derek motor',
        jenisKendaraan: VehicleType.motor,
        namaKendaraan: 'Honda Beat',
        platNomor: 'AB 1234 XY',
      ),
    );
    pesanan[o.id] = o;
    _perubahan.add(null);
    return o;
  }

  /// Meniru mitra menolak permintaan Servis Berkala.
  void tolakOlehMitra(String id, String alasan) =>
      _ubah(id, OrderStatus.cancelled, CancelReason.partnerDeclined, alasan);

  /// Akun yang memanggil batalkan(): null = pelanggan.
  bool sebagaiMitra = false;

  @override
  Future<List<Order>> permintaanServis(String partnerId) async => pesanan.values
      .where(
        (o) =>
            o.serviceType == ServiceType.routine &&
            o.partnerId == partnerId &&
            o.status == OrderStatus.searching &&
            !o.kedaluwarsa(clock.now()),
      )
      .toList();

  /// Meniru mitra menerima pesanan (dikirim lewat aliran realtime).
  void terimaOlehMitra(String id) => _ubah(id, OrderStatus.accepted);

  /// Meniru mitra memajukan status (realtime ke pelanggan).
  void ubahOlehMitra(String id, OrderStatus status) => _ubah(id, status);

  void _ubah(
    String id,
    OrderStatus status, [
    CancelReason? alasan,
    String? catatan,
    int? hargaFinal,
  ]) {
    final o = pesanan[id]!;
    final baru = Order(
      id: o.id,
      customerId: o.customerId,
      // Servis Berkala tidak pernah melepas mitranya (tidak dicari ulang).
      partnerId: o.serviceType == ServiceType.routine
          ? o.partnerId
          : status.ditangani || status == OrderStatus.completed
          ? (o.derek ? agus.id : budi.id)
          : null,
      vehicleId: o.vehicleId,
      scheduledAt: o.scheduledAt,
      distanceKm: o.distanceKm,
      finalPrice: hargaFinal ?? o.finalPrice,
      proofPhotoPath: status == OrderStatus.completed
          ? '${o.id}/proof.jpg'
          : null,
      completedAt: status == OrderStatus.completed ? clock.now() : null,
      serviceType: o.serviceType,
      packageId: o.packageId,
      status: status,
      pickupLat: o.pickupLat,
      pickupLng: o.pickupLng,
      pickupAddress: o.pickupAddress,
      dropoffLat: o.dropoffLat,
      dropoffLng: o.dropoffLng,
      dropoffAddress: o.dropoffAddress,
      issueCategory: o.issueCategory,
      estimatedPrice: o.estimatedPrice,
      searchExpiresAt: o.searchExpiresAt,
      cancelReason: alasan,
      cancelNote: catatan,
      saranDerek: o.saranDerek,
      asalDerekId: o.asalDerekId,
      createdAt: o.createdAt,
      paymentMethod: o.paymentMethod,
      danaDitahan: o.danaDitahan,
      statusBayar: _statusSetelah(o, status, hargaFinal ?? o.finalPrice),
      relasi: o.serviceType == ServiceType.routine
          ? o.relasi
          : const RelasiOrder(),
    );
    pesanan[id] = baru;
    _aliran.add(baru);
    if (o.serviceType == ServiceType.routine) _perubahan.add(null);
  }

  @override
  Stream<Order> pantau(String orderId) =>
      _aliran.stream.where((o) => o.id == orderId);

  @override
  Future<Order> ambil(String orderId) async => pesanan[orderId]!;

  @override
  Future<List<Order>> daftarAktif() async =>
      pesanan.values.where((o) => o.status.aktif).toList().reversed.toList();

  @override
  Future<Order?> servisTerbaru() async => pesanan.values
      .where((o) => o.serviceType == ServiceType.routine)
      .lastOrNull;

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
      _ubah(
        orderId,
        OrderStatus.cancelled,
        sebagaiMitra ? CancelReason.partnerDeclined : CancelReason.customer,
        catatan,
      );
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

  // ---- M4: mitra, pelacakan, bayar, ulasan --------------------------------

  final _perubahan = StreamController<void>.broadcast();
  final _posisi = StreamController<LatLng?>.broadcast();
  final posisiTerkirim = <LatLng>[];
  final ulasan = <(String, int, String?)>[];

  /// Order terbuka yang terlihat mitra (meniru RLS: searching & belum habis).
  @override
  Future<List<Order>> orderTerbuka() async => pesanan.values
      .where(
        (o) =>
            o.status == OrderStatus.searching &&
            o.partnerId == null &&
            o.searchExpiresAt!.isAfter(clock.now()),
      )
      .toList();

  /// Meniru pelanggan membuat order baru yang terlihat mitra.
  Order tambahOrderTerbuka({
    String paketId = 'p-ban-m',
    int harga = 31000,
    PaymentMethod metode = PaymentMethod.cash,
    double? jarakKm,
  }) {
    final o = _baru(
      jarakKm: jarakKm,
      customerId: rina.id,
      packageId: paketId,
      lokasi: const LatLng(-7.7960, 110.3700),
      alamat: 'Jl. Malioboro',
      kendala: 'Ban bocor',
      harga: harga,
      namaPaket: 'Ban bocor (motor)',
      jenis: VehicleType.motor,
      metode: metode,
    );
    _perubahan.add(null);
    return o;
  }

  @override
  Stream<void> perubahanOrder() => _perubahan.stream;

  @override
  Future<List<Order>> aktifMitra(String partnerId) async => pesanan.values
      .where((o) => o.partnerId == partnerId && o.status.ditangani)
      .toList()
      .reversed
      .toList();

  @override
  Future<List<Order>> daftarMitra(String partnerId) async =>
      pesanan.values.where((o) => o.partnerId == partnerId).toList();

  @override
  Future<List<Order>> daftarPelanggan(String customerId) async =>
      pesanan.values.where((o) => o.customerId == customerId).toList();

  @override
  Future<Order> terima(String orderId) async {
    final o = pesanan[orderId]!;
    if (o.status != OrderStatus.searching) {
      throw const PostgrestException(
        message: 'Order sudah diambil mitra lain.',
        code: 'P0001',
      );
    }
    _ubah(orderId, OrderStatus.accepted);
    final baru = pesanan[orderId]!;
    return Order.fromMap({
      ..._keMap(baru),
      'service_catalog': {'name': o.namaPaket, 'vehicle_type': 'motor'},
      'vehicles': {
        'brand': 'Honda',
        'model': 'Beat',
        'plate_number': 'AB 1234 XY',
      },
      'pelanggan': {'full_name': rina.fullName, 'phone': '081200000001'},
    });
  }

  Map<String, dynamic> _keMap(Order o) => {
    'id': o.id,
    'customer_id': o.customerId,
    'partner_id': o.partnerId,
    'vehicle_id': o.vehicleId,
    'service_type': o.serviceType.name,
    'package_id': o.packageId,
    'status': o.status.nilaiDb,
    'pickup_lat': o.pickupLat,
    'pickup_lng': o.pickupLng,
    'pickup_address': o.pickupAddress,
    'dropoff_lat': o.dropoffLat,
    'dropoff_lng': o.dropoffLng,
    'dropoff_address': o.dropoffAddress,
    'distance_km': o.distanceKm,
    'issue_category': o.issueCategory,
    'scheduled_at': o.scheduledAt?.toUtc().toIso8601String(),
    'estimated_price': o.estimatedPrice,
    'final_price': o.finalPrice,
    'search_expires_at': o.searchExpiresAt?.toUtc().toIso8601String(),
    'created_at': o.createdAt.toUtc().toIso8601String(),
    'payment_method': o.paymentMethod?.name,
    'payment_status': o.statusBayar.name,
    'held_amount': o.danaDitahan,
  };

  @override
  Future<Order> ubahStatus(
    String orderId,
    OrderStatus status, {
    int? hargaFinal,
    String? pathBukti,
    int? odometerKm,
  }) async {
    final o = pesanan[orderId]!;
    if (status == OrderStatus.completed && o.menungguJawabanDerek) {
      throw const PostgrestException(
        message: 'Tunggu jawaban pelanggan soal derek dulu.',
        code: '22023',
      );
    }
    if (status == OrderStatus.completed &&
        !o.derekDisetujui &&
        (hargaFinal ?? 0) > o.batasHarga) {
      throw const PostgrestException(
        message:
            'Harga final jauh di atas estimasi. Minta persetujuan pelanggan '
            'dulu.',
        code: '22023',
      );
    }
    _ubah(
      orderId,
      status,
      null,
      null,
      o.derekDisetujui ? o.biayaCek : hargaFinal,
    );
    return pesanan[orderId]!;
  }

  @override
  Future<String> unggahBukti(String orderId, Uint8List foto) async =>
      '$orderId/proof.jpg';

  @override
  Future<String> urlFoto(String path) async => 'https://contoh.test/$path';

  @override
  Future<void> kirimPosisi(String orderId, String partnerId, LatLng p) async {
    posisiTerkirim.add(p);
    _posisi.add(p);
  }

  @override
  Stream<LatLng?> pantauPosisiMitra(String orderId) => _posisi.stream;

  @override
  Future<Order> bayar(String orderId, PaymentMethod metode) async {
    final o = pesanan[orderId]!;
    final baru = Order.fromMap({
      ..._keMap(o),
      'payment_status': 'paid',
      'payment_method': metode.name,
    }).lengkapiDari(o);
    pesanan[orderId] = baru;
    return baru;
  }

  @override
  Future<void> kirimUlasan(Order order, int rating, String? komentar) async {
    ulasan.add((order.id, rating, komentar));
  }

  @override
  Future<Order?> belumDibayar() async =>
      pesanan.values.where((o) => o.perluBayar).lastOrNull;
}

/// Pengganti MitraService: status online & layanan di memori.
class FakeMitraService implements MitraService {
  final online = <String, bool>{};
  final presence = <String, LatLng>{};
  Set<String> layanan = const {};

  @override
  Future<void> aturOnline(String partnerId, {required bool online}) async {
    this.online[partnerId] = online;
  }

  @override
  Future<void> kirimPresence(String partnerId, LatLng posisi) async {
    presence[partnerId] = posisi;
  }

  @override
  Future<Set<String>> layananSaya(String partnerId) async => layanan;

  int? radiusTersimpan;
  Set<VehicleType>? kendaraanTersimpan;
  bool gagalSimpan = false;

  @override
  Future<void> simpanLayanan(
    String partnerId, {
    required Set<String> paket,
    required int radiusKm,
    required Set<VehicleType> kendaraan,
  }) async {
    if (gagalSimpan) throw const SocketException('offline');
    layanan = paket;
    radiusTersimpan = radiusKm;
    kendaraanTersimpan = kendaraan;
  }
}

/// Notifikasi di tes cukup dicatat.
/// Pengganti ChatService: pesan di memori, bisa dibuat gagal kirim.
class FakeChatService implements ChatService {
  final pesan = <Pesan>[];
  final dibaca = <String>[]; // order yang ditandai dibaca
  final _aliran = StreamController<void>.broadcast();
  bool gagalKirim = false;
  bool gagalMuat = false;
  int unggahan = 0;

  /// Akun yang memakai aplikasi, untuk menandai pesan lawannya dibaca.
  String? pemakai;

  List<Pesan> _pada(String orderId) =>
      pesan.where((p) => p.orderId == orderId).toList();

  /// Pesan masuk dari lawan bicara (realtime).
  void masuk(Order o, String pengirim, String isi, {String? nama}) {
    pesan.add(
      Pesan(
        id: 'm-${pesan.length + 1}',
        orderId: o.id,
        partnerId: o.partnerId!,
        senderId: pengirim,
        isi: isi,
        namaPengirim: nama,
        createdAt: clock.now(),
      ),
    );
    _aliran.add(null);
  }

  @override
  Stream<List<Pesan>> pantau(String orderId) async* {
    if (gagalMuat) throw TimeoutException('putus');
    yield _pada(orderId);
    yield* _aliran.stream.map((_) => _pada(orderId));
  }

  @override
  Future<Pesan> kirim({
    required String id,
    required String orderId,
    String? isi,
    String? pathFoto,
  }) async {
    if (gagalKirim) throw TimeoutException('putus');
    final p = Pesan(
      id: id,
      orderId: orderId,
      partnerId: budi.id,
      senderId: pemakai!,
      isi: isi,
      pathFoto: pathFoto,
      createdAt: clock.now(),
    );
    if (!pesan.any((x) => x.id == id)) pesan.add(p);
    _aliran.add(null);
    return p;
  }

  @override
  Future<String> unggahFoto(String orderId, String id, Uint8List foto) async {
    unggahan++;
    return '$orderId/chat-$id.jpg';
  }

  @override
  Future<void> tandaiDibaca(String orderId) async {
    dibaca.add(orderId);
    for (var i = 0; i < pesan.length; i++) {
      final p = pesan[i];
      if (p.orderId != orderId || p.senderId == pemakai || p.dibaca) continue;
      pesan[i] = Pesan(
        id: p.id,
        orderId: p.orderId,
        partnerId: p.partnerId,
        senderId: p.senderId,
        isi: p.isi,
        createdAt: p.createdAt,
        dibaca: true,
      );
    }
    _aliran.add(null);
  }

  @override
  Future<List<Pesan>> belumDibaca(String userId) async =>
      pesan.where((p) => p.senderId != userId && !p.dibaca).toList();

  @override
  Stream<void> perubahan() => _aliran.stream;
}

class FakeNotificationService implements NotificationService {
  final tampil = <String>[];
  int kaliMintaIzin = 0;

  @override
  Future<void> init() async {}

  @override
  Future<void> mintaIzin() async => kaliMintaIzin++;

  @override
  Future<void> tampilkan({
    required int id,
    required String judul,
    required String isi,
  }) async {
    tampil.add('$judul: $isi');
  }
}

/// Profil yang sama dengan status verifikasi baru.
Profile denganStatus(
  Profile p,
  VerificationStatus status, {
  bool percobaan = false,
}) => Profile(
  id: p.id,
  fullName: p.fullName,
  role: p.role,
  phone: p.phone,
  partnerType: p.partnerType,
  isDemo: p.isDemo,
  verificationStatus: status,
  isProbation: percobaan,
);

/// Pengganti PendaftaranService yang meniru aturan RPC di schema.sql
/// bagian 14. Status mitra disimpan di [profil].
class FakePendaftaranService implements PendaftaranService {
  FakePendaftaranService([FakeProfileService? profil])
    : profil = profil ?? FakeProfileService();

  final FakeProfileService profil;

  /// Baris partner_applications per id pengguna.
  final baris = <String, Map<String, dynamic>>{};
  final kuis = <String, List<HasilKuis>>{};
  final isian = <Map<String, dynamic>>[];
  final fotoDihapus = <String>[];
  final keputusan =
      <
        ({
          String userId,
          VerificationStatus status,
          String? catatan,
          Set<String> ulang,
        })
      >[];
  final _aliran = StreamController<void>.broadcast();

  /// Akun yang memakai aplikasi (pengganti auth.uid()).
  String pemakai = dedi.id;

  /// Jawaban benar yang diberikan server saat kuis dinilai.
  int skorBerikutnya = 13;
  List<int?>? jawabanTerakhir;
  Duration sisaKuis = kKuisBatasWaktu;

  bool gagalMuat = false;
  bool gagalUnggah = false;
  bool gagalKirimKuis = false;
  bool gagalKirimPengajuan = false;
  bool gagalHapus = false;
  int _nomor = 0;

  static const _putus = SocketException('offline');

  Map<String, dynamic> _buka(String userId) => baris.putIfAbsent(
    userId,
    () => {
      'id': 'a-$userId',
      'user_id': userId,
      'photo_code': 'MG-7K42',
      'partner_documents': <Map<String, dynamic>>[],
    },
  );

  void _status(String userId, VerificationStatus s, {bool percobaan = false}) {
    final p = profil.profil[userId];
    if (p == null) return;
    profil.profil[userId] = denganStatus(p, s, percobaan: percobaan);
  }

  List<Map<String, dynamic>> _dokumen(String userId) =>
      _buka(userId)['partner_documents'] as List<Map<String, dynamic>>;

  void tambahFoto(String userId, SlotFoto s, {String? path, bool? diterima}) {
    _dokumen(userId)
      ..removeWhere((d) => d['doc_type'] == s.$1.db && d['slot'] == s.$2)
      ..add({
        'id': 'd-${s.$1.db}-${s.$2}',
        'doc_type': s.$1.db,
        'slot': s.$2,
        'storage_path': path ?? '$userId/${s.$1.db}-${++_nomor}.jpg',
        'is_verified': diterima,
      });
  }

  /// Pengajuan lengkap yang siap diperiksa admin.
  void tambahContoh(Profile p, {bool contoh = false}) {
    profil.profil.putIfAbsent(p.id, () => p);
    final tipe = p.partnerType!;
    _buka(p.id).addAll({
      'nik_last4': '1234',
      'consent_at': '2026-12-20T02:00:00Z',
      'specialization': ['motor'],
      'experience_years': 3,
      'tools': ['obeng', 'tang'],
      if (tipe == PartnerType.bengkel) ...{
        'business_name': 'Bengkel Maju Jaya',
        'business_address': 'Jl. Kaliurang KM 5',
        'business_lat': -7.75,
        'business_lng': 110.38,
        'mechanic_name': 'Joko',
      },
      if (tipe == PartnerType.towing) ...{
        'tow_type': 'flatbed',
        'tow_capacity_kg': 3000,
      },
      'quiz_passed': true,
      'submitted_at': '2026-12-21T02:00:00Z',
    });
    for (final s in [...dokumenWajib(tipe), ...buktiWajib(tipe)]) {
      tambahFoto(
        p.id,
        s,
        path: contoh ? 'contoh/${s.$1.db}-${s.$2}.jpg' : null,
      );
    }
    kuis[p.id] = [
      HasilKuis(
        id: 'q-${p.id}',
        mulai: DateTime.utc(2026, 12, 21, 1),
        selesai: DateTime.utc(2026, 12, 21, 1, 15),
        skor: 13,
        lulus: true,
        perKategori: const {'mesin': 4, 'kelistrikan': 4, 'keselamatan': 5},
      ),
    ];
  }

  /// Admin di HP lain memutuskan pengajuan.
  void putusanDariAdmin(
    String userId,
    VerificationStatus status, {
    String? catatan,
    Set<SlotFoto> ulang = const {},
  }) {
    _putuskan(userId, status, catatan, {
      for (final s in ulang) 'd-${s.$1.db}-${s.$2}',
    });
    _aliran.add(null);
  }

  void _putuskan(
    String userId,
    VerificationStatus status,
    String? catatan,
    Set<String> ulang,
  ) {
    _buka(userId).addAll({
      'review_note': catatan,
      'reviewed_at': clock.now().toUtc().toIso8601String(),
    });
    for (final d in _dokumen(userId)) {
      d['is_verified'] = switch (status) {
        VerificationStatus.verified => true,
        VerificationStatus.needsRevision => !ulang.contains(d['id']),
        _ => d['is_verified'],
      };
    }
    _status(userId, status, percobaan: status == VerificationStatus.verified);
  }

  @override
  Future<PengajuanMitra?> ambil(String userId) async {
    if (gagalMuat) throw _putus;
    final b = baris[userId];
    if (b == null) return null;
    return PengajuanMitra.fromMap(b, kuis: kuis[userId] ?? const []);
  }

  @override
  Future<void> simpan(IsianPengajuan data) async {
    final params = data.keParams();
    isian.add(params);
    final b = _buka(pemakai);
    for (final MapEntry(:key, :value) in params.entries) {
      if (key == 'p_consent_version') {
        b['consent_at'] = '2026-12-20T02:00:00Z';
      } else {
        b[key.substring(2)] = value == '' ? null : value;
      }
    }
  }

  @override
  Future<void> unggah(String userId, SlotFoto slot, Uint8List foto) async {
    if (gagalUnggah) throw _putus;
    tambahFoto(userId, slot);
  }

  @override
  Future<SesiKuis> mulaiKuis() async {
    final daftar = kuis.putIfAbsent(pemakai, () => []);
    if (daftar.firstOrNull?.masihBerjalan != true) {
      daftar.insert(
        0,
        HasilKuis(id: 'q-${daftar.length + 1}', mulai: clock.now()),
      );
    }
    return SesiKuis(
      id: daftar.first.id,
      batas: clock.now().add(sisaKuis),
      soal: [
        for (var i = 1; i <= kKuisJumlahSoal; i++)
          SoalKuis('Pertanyaan $i?', ['A$i', 'B$i', 'C$i', 'D$i']),
      ],
    );
  }

  @override
  Future<HasilKuis> kirimKuis(String id, List<int?> jawaban) async {
    if (gagalKirimKuis) throw _putus;
    jawabanTerakhir = [...jawaban];
    final daftar = kuis[pemakai]!;
    final hasil = HasilKuis(
      id: id,
      mulai: daftar.first.mulai,
      selesai: clock.now(),
      skor: skorBerikutnya,
      lulus: skorBerikutnya >= kKuisMinBenar,
    );
    daftar[0] = hasil;
    if (hasil.lulus) _buka(pemakai)['quiz_passed'] = true;
    return hasil;
  }

  @override
  Future<void> kirimPengajuan() async {
    if (gagalKirimPengajuan) throw _putus;
    _buka(pemakai)['submitted_at'] = clock.now().toUtc().toIso8601String();
    _status(pemakai, VerificationStatus.pendingVerification);
  }

  @override
  Future<void> daftarUlang() async {
    _buka(pemakai).addAll({'submitted_at': null, 'reviewed_at': null});
    _dokumen(pemakai).clear();
    _status(pemakai, VerificationStatus.draft);
  }

  @override
  Future<void> ulangiDemo(PengajuanMitra pengajuan) async {
    baris.remove(pengajuan.userId);
    kuis.remove(pengajuan.userId);
    _status(pengajuan.userId, VerificationStatus.draft);
  }

  @override
  Stream<void> perubahan(String userId) => _aliran.stream;

  @override
  Future<List<PengajuanMitra>> semuaPengajuan() async {
    if (gagalMuat) throw _putus;
    return [
      for (final b in baris.entries)
        if (b.value['submitted_at'] != null)
          PengajuanMitra.fromMap(
            b.value,
            kuis: kuis[b.key] ?? const [],
            profil: profil.profil[b.key],
          ),
    ];
  }

  @override
  Future<void> putuskan(
    String userId,
    VerificationStatus status, {
    String? catatan,
    Set<String> perluUlang = const {},
  }) async {
    if (profil.profil[userId]?.verificationStatus !=
        VerificationStatus.pendingVerification) {
      throw const PostgrestException(
        message: 'Pengajuan ini sudah tidak menunggu verifikasi.',
        code: '22023',
      );
    }
    keputusan.add((
      userId: userId,
      status: status,
      catatan: catatan,
      ulang: {...perluUlang},
    ));
    _putuskan(userId, status, catatan, perluUlang);
  }

  @override
  Future<void> hapusFoto(List<DokumenMitra> dokumen) async {
    if (dokumen.isEmpty) return;
    if (gagalHapus) throw _putus;
    final id = {for (final d in dokumen) d.id};
    fotoDihapus.addAll(id);
    for (final b in baris.values) {
      (b['partner_documents'] as List).removeWhere((d) => id.contains(d['id']));
    }
  }

  /// PNG 1×1 piksel, cukup untuk memeriksa bahwa foto ditampilkan.
  static final foto = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9Q'
      'DwADhgGAWjR9awAAAABJRU5ErkJggg==',
    ),
  );

  @override
  Future<Uint8List> unduhFoto(String path) async {
    if (gagalMuat) throw _putus;
    return foto;
  }
}

/// Pengganti DealerService yang meniru aturan RPC dealer di database: slot per
/// jam, kapasitas satu, satu booking per kendaraan, dan jatah gratis.
class FakeDealerService implements DealerService {
  FakeDealerService([this.kendaraan]);

  /// Bila diisi, jatah gratisnya berkurang saat servis selesai.
  final FakeVehicleService? kendaraan;

  final booking = <BookingDealer>[];

  /// Jam (WIB) yang sudah penuh di semua dealer.
  Set<int> jamPenuh = {};
  final permintaan = <PermintaanDealer>[];

  List<Dealer> dealer = const [
    Dealer(
      id: 'd-sinar',
      nama: 'AHAZZ Sinar Jaya Motor',
      merek: 'Honda',
      alamat: 'Jl. Kaliurang Km 6, Sleman',
      lokasi: LatLng(-7.756, 110.379),
      rating: 4.8,
      bisaKeRumah: true,
      biayaKunjungan: 25000,
      hargaReguler: 75000,
      estimasiSukuCadang: 45000,
      jarakKm: 1.8,
    ),
    Dealer(
      id: 'd-kaliurang',
      nama: 'AHAZZ Kaliurang',
      merek: 'Honda',
      alamat: 'Jl. Kaliurang Km 9, Sleman',
      lokasi: LatLng(-7.733, 110.386),
      rating: 4.6,
      bisaKeRumah: false,
      biayaKunjungan: 0,
      hargaReguler: 70000,
      estimasiSukuCadang: 45000,
      jarakKm: 3.2,
    ),
  ];

  /// Jam [jam] WIB pada [tanggal].
  static DateTime jamWib(DateTime tanggal, int jam) =>
      DateTime.utc(tanggal.year, tanggal.month, tanggal.day, jam - 7);

  bool _penuh(String dealerId, DateTime mulai, [String? kecuali]) =>
      jamPenuh.contains(keWib(mulai).hour) ||
      booking.any(
        (b) =>
            b.dealer.id == dealerId &&
            b.id != kecuali &&
            b.status.berjalan &&
            b.jadwal.isAtSameMomentAs(mulai),
      );

  @override
  Future<List<Dealer>> terdekat(String kendaraanId, LatLng lokasi) async {
    final besok = keWib(clock.now()).add(const Duration(days: 1));
    return [
      for (final d in dealer)
        Dealer(
          id: d.id,
          nama: d.nama,
          merek: d.merek,
          alamat: d.alamat,
          lokasi: d.lokasi,
          rating: d.rating,
          bisaKeRumah: d.bisaKeRumah,
          biayaKunjungan: d.biayaKunjungan,
          hargaReguler: d.hargaReguler,
          estimasiSukuCadang: d.estimasiSukuCadang,
          jarakKm: d.jarakKm,
          slotTerdekat: jamWib(besok, 9),
        ),
    ];
  }

  @override
  Future<List<SlotDealer>> slot(String dealerId, DateTime tanggal) async => [
    for (var j = 8; j <= 15; j++)
      if (!jamWib(
        tanggal,
        j,
      ).isBefore(clock.now().add(const Duration(hours: 1))))
        SlotDealer(
          jamWib(tanggal, j),
          penuh: _penuh(dealerId, jamWib(tanggal, j)),
        ),
  ];

  @override
  Future<BookingDealer> buat(PermintaanDealer p) async {
    if (_penuh(p.dealer.id, p.jadwal)) {
      throw const PostgrestException(
        message: 'Jam itu baru saja penuh. Pilih jam lain.',
        code: 'P0001',
      );
    }
    permintaan.add(p);
    final b = BookingDealer(
      id: 'b-${booking.length + 1}',
      kode: 'DLR-2612-${(booking.length + 457).toString().padLeft(4, '0')}',
      dealer: p.dealer,
      mode: p.mode,
      jadwal: p.jadwal,
      biayaJasa: p.gratis ? 0 : p.dealer.hargaReguler,
      biayaKunjungan: p.mode == ModeDealer.keRumah
          ? p.dealer.biayaKunjungan
          : 0,
      estimasiSukuCadang: p.dealer.estimasiSukuCadang,
      status: StatusDealer.dikonfirmasi,
      dibuat: clock.now(),
      kendaraanId: p.kendaraan.id,
      namaKendaraan: p.kendaraan.nama,
      platNomor: p.kendaraan.plateNumber,
      jenisKendaraan: p.kendaraan.type,
      nomorGratis: p.gratis ? p.kendaraan.freeServiceUsed + 1 : null,
      catatan: p.catatan,
      alamatKunjungan: p.mode == ModeDealer.keRumah ? p.alamat : null,
    );
    booking.add(b);
    return b;
  }

  BookingDealer _ganti(
    String id, {
    DateTime? jadwal,
    StatusDealer? status,
    String? alasan,
    int? km,
  }) {
    final i = booking.indexWhere((b) => b.id == id);
    final b = booking[i];
    return booking[i] = BookingDealer(
      id: b.id,
      kode: b.kode,
      dealer: b.dealer,
      mode: b.mode,
      jadwal: jadwal ?? b.jadwal,
      biayaJasa: b.biayaJasa,
      biayaKunjungan: b.biayaKunjungan,
      estimasiSukuCadang: b.estimasiSukuCadang,
      status: status ?? b.status,
      dibuat: b.dibuat,
      kendaraanId: b.kendaraanId,
      namaKendaraan: b.namaKendaraan,
      platNomor: b.platNomor,
      jenisKendaraan: b.jenisKendaraan,
      nomorGratis: b.nomorGratis,
      catatan: b.catatan,
      alamatKunjungan: b.alamatKunjungan,
      alasanBatal: alasan,
      odometerKm: km,
      diperbarui: clock.now(),
    );
  }

  @override
  Future<BookingDealer> ubahJadwal(String id, DateTime jadwal) async =>
      _ganti(id, jadwal: jadwal);

  @override
  Future<BookingDealer> batalkan(String id, String alasan) async =>
      _ganti(id, status: StatusDealer.dibatalkan, alasan: alasan);

  @override
  Future<BookingDealer> lanjutkan(String id, {int? odometerKm}) async {
    final b = booking.firstWhere((b) => b.id == id);
    final berikut =
        StatusDealer.tahap[StatusDealer.tahap.indexOf(b.status) + 1];
    final garasi = kendaraan;
    if (berikut == StatusDealer.selesai && garasi != null) {
      garasi.odometer = {...garasi.odometer, b.kendaraanId!: odometerKm!};
      if (b.nomorGratis != null) {
        garasi.kendaraan = [
          for (final v in garasi.kendaraan)
            v.id != b.kendaraanId
                ? v
                : Vehicle(
                    id: v.id,
                    type: v.type,
                    brand: v.brand,
                    model: v.model,
                    plateNumber: v.plateNumber,
                    isPrimary: v.isPrimary,
                    freeServiceTotal: v.freeServiceTotal,
                    freeServiceUsed: v.freeServiceUsed + 1,
                    freeServiceMaxKm: v.freeServiceMaxKm,
                  ),
        ];
      }
    }
    return _ganti(id, status: berikut, km: odometerKm);
  }

  @override
  Future<List<BookingDealer>> daftar() async => booking.reversed.toList();

  @override
  Future<List<BookingDealer>> berjalan() async =>
      booking.where((b) => b.status.berjalan).toList()
        ..sort((a, b) => a.jadwal.compareTo(b.jadwal));
}

const budiFavorit = MitraFavorit(
  id: 'u-budi',
  nama: 'Budi Santoso',
  tipe: PartnerType.montir,
  rating: 4.67,
  jumlahUlasan: 3,
  tersedia: true,
);
const agusFavorit = MitraFavorit(
  id: 'u-agus',
  nama: 'Agus Derek',
  tipe: PartnerType.towing,
  tersedia: true,
);

/// Favorit di memori. [kenal] = semua mitra yang bisa disimpan.
class FakeFavoritService implements FavoritService {
  FakeFavoritService([List<MitraFavorit> awal = const []])
    : favorit = [for (final m in awal) m.id],
      kenal = {
        for (final m in [budiFavorit, agusFavorit, ...awal]) m.id: m,
      };

  final List<String> favorit;
  final Map<String, MitraFavorit> kenal;
  Object? galat;

  /// Diisi untuk menahan jawaban daftar() sampai selesai.
  Completer<void>? tahanDaftar;

  @override
  Future<List<MitraFavorit>> daftar() async {
    if (galat != null) throw galat!;
    final hasil = [for (final id in favorit) ?kenal[id]];
    await tahanDaftar?.future;
    return hasil;
  }

  @override
  Future<void> ubah(String mitraId, {required bool favorit}) async {
    if (galat != null) throw galat!;
    this.favorit.remove(mitraId);
    if (favorit) this.favorit.insert(0, mitraId);
  }
}

const rumah = AlamatTersimpan(
  id: 'a-rumah',
  label: 'Rumah',
  titik: LatLng(-7.75, 110.38),
  alamat: 'Jl. Kaliurang Km 5, pagar hijau',
);
const ibu = KontakDarurat(id: 'k-ibu', nama: 'Ibu', hp: '081122334455');

/// Alamat tersimpan & kontak darurat di memori.
class FakeDataPribadiService implements DataPribadiService {
  FakeDataPribadiService({
    List<AlamatTersimpan> alamat = const [],
    List<KontakDarurat> kontak = const [],
  }) : alamat = [...alamat],
       kontak = [...kontak];

  final List<AlamatTersimpan> alamat;
  final List<KontakDarurat> kontak;
  Object? galat;
  int _nomor = 0;

  void _cek() {
    if (galat != null) throw galat!;
  }

  @override
  Future<List<AlamatTersimpan>> daftarAlamat() async {
    _cek();
    return [...alamat];
  }

  @override
  Future<void> simpanAlamat(AlamatTersimpan isi) async {
    _cek();
    final baru = AlamatTersimpan(
      id: isi.id.isEmpty ? 'a${++_nomor}' : isi.id,
      label: isi.label,
      titik: isi.titik,
      alamat: isi.alamat,
    );
    final i = alamat.indexWhere((a) => a.id == baru.id);
    i < 0 ? alamat.add(baru) : alamat[i] = baru;
  }

  @override
  Future<void> hapusAlamat(String id) async {
    _cek();
    alamat.removeWhere((a) => a.id == id);
  }

  @override
  Future<List<KontakDarurat>> daftarKontak() async {
    _cek();
    return [...kontak];
  }

  @override
  Future<void> simpanKontak(KontakDarurat isi) async {
    _cek();
    final baru = KontakDarurat(
      id: isi.id.isEmpty ? 'k${++_nomor}' : isi.id,
      nama: isi.nama,
      hp: isi.hp,
    );
    final i = kontak.indexWhere((k) => k.id == baru.id);
    i < 0 ? kontak.add(baru) : kontak[i] = baru;
  }

  @override
  Future<void> hapusKontak(String id) async {
    _cek();
    kontak.removeWhere((k) => k.id == id);
  }
}

/// Mencatat apa yang dibagikan; [bisaBuka] false = tidak ada aplikasinya.
class FakeBagikanService implements BagikanService {
  bool bisaBuka = true;
  final teksDibagikan = <String>[];
  final gambarDibagikan = <(String, Uint8List)>[];
  final kirimWhatsApp = <(String, String)>[];
  final ditelepon = <String>[];

  @override
  Future<void> teks(String isi) async => teksDibagikan.add(isi);

  @override
  Future<void> gambar(
    Uint8List png, {
    required String namaFile,
    required String teks,
  }) async => gambarDibagikan.add((namaFile, png));

  @override
  Future<bool> whatsapp(String hp, String isi) async {
    kirimWhatsApp.add((hp, isi));
    return bisaBuka;
  }

  @override
  Future<bool> telepon(String nomor) async {
    ditelepon.add(nomor);
    return bisaBuka;
  }
}
