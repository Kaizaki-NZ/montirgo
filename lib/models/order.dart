import 'package:latlong2/latlong.dart';

import '../core/estimasi.dart';
import 'profile.dart';
import 'service_package.dart';
import 'vehicle.dart';

/// Status pesanan, sama dengan enum order_status di database.
/// Label mengikuti ALUR.md bagian 5 (Darurat / Derek).
enum OrderStatus {
  searching('Mencari Montir'),
  accepted('Diterima'),
  onTheWay('Menuju Lokasi'),
  inProgress('Dikerjakan'),
  completed('Selesai'),
  cancelled('Dibatalkan');

  const OrderStatus(this.label);

  final String label;

  static OrderStatus dari(String nilai) => switch (nilai) {
    'on_the_way' => OrderStatus.onTheWay,
    'in_progress' => OrderStatus.inProgress,
    _ => OrderStatus.values.byName(nilai),
  };

  /// Nilai di database (snake_case), untuk RPC update_order_status.
  String get nilaiDb => switch (this) {
    OrderStatus.onTheWay => 'on_the_way',
    OrderStatus.inProgress => 'in_progress',
    _ => name,
  };

  /// Label untuk jenis layanan tertentu. Servis Berkala memakai kata sendiri
  /// di dua tahap awal karena ditujukan ke satu mitra & dijadwalkan.
  String labelUntuk(ServiceType jenis) => switch (this) {
    OrderStatus.searching when jenis == ServiceType.routine =>
      'Menunggu Konfirmasi',
    OrderStatus.accepted when jenis == ServiceType.routine => 'Terjadwal',
    OrderStatus.searching when jenis == ServiceType.towing => 'Mencari Derek',
    _ => label,
  };

  /// Pesanan masih berjalan (tampil di kartu Pesanan Aktif).
  bool get aktif =>
      this != OrderStatus.completed && this != OrderStatus.cancelled;

  /// Sudah ada mitra yang menangani dan belum selesai.
  bool get ditangani =>
      this == OrderStatus.accepted ||
      this == OrderStatus.onTheWay ||
      this == OrderStatus.inProgress;

  /// Pelanggan & mitra masih boleh membatalkan (sebelum dikerjakan).
  bool get bisaDibatalkan =>
      this == OrderStatus.searching ||
      this == OrderStatus.accepted ||
      this == OrderStatus.onTheWay;
}

/// Alasan batal, sama dengan kolom cancel_reason.
enum CancelReason { customer, noPartner, partnerDeclined }

/// Metode bayar (simulasi). UI selalu menulis "Tunai / Digital".
enum PaymentMethod {
  cash('Tunai'),
  digital('Digital');

  const PaymentMethod(this.label);

  final String label;
}

/// Keadaan uangnya, sama dengan enum payment_status di database.
enum StatusBayar {
  /// Belum dibayar (Tunai sebelum order selesai).
  unpaid,

  /// Dana digital ditahan aplikasi. Bila order sudah selesai, artinya masih
  /// ada kekurangan yang harus dibayar pelanggan.
  held,

  /// Uang sudah diterima mitra.
  paid,

  /// Dana digital dikembalikan karena order batal.
  refunded;

  static StatusBayar dari(Object? nilai) =>
      values.where((s) => s.name == nilai).firstOrNull ?? unpaid;
}

/// Jawaban pelanggan atas saran derek dari montir.
enum JawabanDerek { menunggu, disetujui, ditolak }

/// Montir menilai kendaraan tidak bisa diperbaiki di tempat dan menyarankan
/// derek ke [tujuan]. Null di [Order.saranDerek] bila belum pernah disarankan
/// atau sarannya ditarik kembali.
class SaranDerek {
  const SaranDerek({
    required this.alasan,
    required this.jawaban,
    this.tujuan,
    this.alamatTujuan,
  });

  final String alasan;
  final JawabanDerek jawaban;
  final LatLng? tujuan;
  final String? alamatTujuan;

  static SaranDerek? dari(Map<String, dynamic> map) {
    final perlu = map['needs_towing'] == true;
    final dijawab = map['towing_answered_at'] != null;
    if (!perlu && !dijawab) return null;
    final lat = angkaDb(map['towing_lat']), lng = angkaDb(map['towing_lng']);
    return SaranDerek(
      alasan: map['towing_reason'] as String? ?? '-',
      jawaban: !dijawab
          ? JawabanDerek.menunggu
          : perlu
          ? JawabanDerek.disetujui
          : JawabanDerek.ditolak,
      tujuan: lat == null || lng == null ? null : LatLng(lat, lng),
      alamatTujuan: map['towing_address'] as String?,
    );
  }
}

/// Jawaban pelanggan atas harga yang diajukan mitra.
enum JawabanHarga { menunggu, disetujui, ditolak }

/// Harga final yang jauh di atas estimasi, sehingga perlu persetujuan pelanggan
/// dulu (batasnya [batasHargaFinal]). Null di [Order.ajuanHarga] bila belum
/// pernah diajukan atau ajuannya ditarik kembali.
class AjuanHarga {
  const AjuanHarga({
    required this.harga,
    required this.alasan,
    required this.jawaban,
  });

  final int harga;
  final String alasan;
  final JawabanHarga jawaban;

  static AjuanHarga? dari(Map<String, dynamic> map) {
    final harga = map['proposed_price'] as int?;
    final jawaban = switch (map['price_status']) {
      'pending' => JawabanHarga.menunggu,
      'approved' => JawabanHarga.disetujui,
      'rejected' => JawabanHarga.ditolak,
      _ => null,
    };
    if (harga == null || jawaban == null) return null;
    return AjuanHarga(
      harga: harga,
      alasan: map['price_reason'] as String? ?? '-',
      jawaban: jawaban,
    );
  }
}

/// Satu pesanan (tabel orders). Hanya kolom yang dipakai aplikasi.
class Order {
  const Order({
    required this.id,
    required this.customerId,
    required this.serviceType,
    required this.packageId,
    required this.status,
    required this.pickupLat,
    required this.pickupLng,
    required this.createdAt,
    this.partnerId,
    this.vehicleId,
    this.pickupAddress,
    this.dropoffLat,
    this.dropoffLng,
    this.dropoffAddress,
    this.scheduledAt,
    this.issueCategory,
    this.issueDescription,
    this.issuePhotoPath,
    this.proofPhotoPath,
    this.odometerKm,
    this.distanceKm,
    this.estimatedPrice,
    this.finalPrice,
    this.platformFee,
    this.partnerEarning,
    this.paymentMethod,
    this.statusBayar = StatusBayar.unpaid,
    this.danaDitahan,
    this.searchExpiresAt,
    this.cancelReason,
    this.cancelNote,
    this.saranDerek,
    this.ajuanHarga,
    this.asalDerekId,
    this.acceptedAt,
    this.completedAt,
    this.relasi = const RelasiOrder(),
  });

  final String id;
  final String customerId;
  final String? partnerId;
  final String? vehicleId;
  final ServiceType serviceType;
  final String packageId;
  final OrderStatus status;
  final double pickupLat;
  final double pickupLng;
  final String? pickupAddress;

  /// Tujuan pengantaran (hanya Derek).
  final double? dropoffLat;
  final double? dropoffLng;
  final String? dropoffAddress;

  /// Jadwal servis (hanya Servis Berkala).
  final DateTime? scheduledAt;
  final String? issueCategory;
  final String? issueDescription;
  final String? issuePhotoPath;
  final String? proofPhotoPath;
  final int? odometerKm;
  final double? distanceKm;
  final int? estimatedPrice;
  final int? finalPrice;
  final int? platformFee;
  final int? partnerEarning;
  final PaymentMethod? paymentMethod;
  final StatusBayar statusBayar;

  /// Dana digital yang ditahan saat memesan (sebesar estimasi waktu itu).
  final int? danaDitahan;
  final DateTime? searchExpiresAt;
  final CancelReason? cancelReason;
  final String? cancelNote;

  /// Saran derek dari montir untuk order Darurat / Servis Berkala ini.
  final SaranDerek? saranDerek;

  /// Harga di atas batas yang diajukan mitra ke pelanggan.
  final AjuanHarga? ajuanHarga;

  /// Order montir yang berlanjut menjadi pesanan Derek ini.
  final String? asalDerekId;
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? completedAt;

  /// Data dari tabel lain (paket, kendaraan, pelanggan, mitra, ulasan).
  /// Hanya ada bila di-select dengan embed; baris realtime tidak membawanya.
  final RelasiOrder relasi;

  String? get namaPaket => relasi.namaPaket;
  VehicleType? get jenisKendaraan => relasi.jenisKendaraan;
  String? get namaKendaraan => relasi.namaKendaraan;

  /// Judul singkat: kendala yang dipilih, atau nama paket.
  String get judul {
    final paket = namaPaket;
    return issueCategory ??
        (paket == null ? serviceType.label : tanpaJenisKendaraan(paket));
  }

  bool get derek => serviceType == ServiceType.towing;

  /// Chat dibuka sejak mitra menerima sampai pekerjaan selesai (sama dengan
  /// aturan send_message di database).
  bool get bisaChat =>
      partnerId != null && status.aktif && status != OrderStatus.searching;

  /// Montir menyarankan derek dan pelanggan belum menjawab.
  bool get menungguJawabanDerek =>
      status == OrderStatus.inProgress &&
      saranDerek?.jawaban == JawabanDerek.menunggu;

  /// Pelanggan setuju diderek: order ini ditutup dengan [biayaCek].
  bool get derekDisetujui => saranDerek?.jawaban == JawabanDerek.disetujui;

  bool get derekDitolak => saranDerek?.jawaban == JawabanDerek.ditolak;

  /// Mitra mengajukan harga dan pelanggan belum menjawab.
  bool get menungguJawabanHarga =>
      status == OrderStatus.inProgress &&
      ajuanHarga?.jawaban == JawabanHarga.menunggu;

  /// Harga final tertinggi yang diterima database saat ini: batas dari
  /// estimasi, atau harga yang sudah disetujui pelanggan.
  int get batasHarga {
    final batas = batasHargaFinal(estimatedPrice ?? 0);
    final a = ajuanHarga;
    final disetujui = a != null && a.jawaban == JawabanHarga.disetujui;
    return disetujui && a.harga > batas ? a.harga : batas;
  }

  /// Biaya montir datang & mengecek, ditagih bila kendaraan jadi diderek.
  /// Sama dengan hitungan database (update_order_status).
  int get biayaCek => biayaCekMontir(distanceKm);

  bool get sudahDibayar => statusBayar == StatusBayar.paid;

  /// Selesai tetapi belum lunas: ada kekurangan dana digital, atau pesanan
  /// lama yang cara bayarnya belum dipilih.
  bool get perluBayar => status == OrderStatus.completed && !sudahDibayar;

  /// Sudah selesai dan pelanggan belum memberi ulasan.
  bool get perluUlasan =>
      status == OrderStatus.completed && !relasi.punyaUlasan;

  /// Kekurangan yang harus dibayar bila harga final melebihi dana ditahan.
  int get kekurangan {
    final ditahan = danaDitahan, akhir = finalPrice;
    final kurang =
        perluBayar && statusBayar == StatusBayar.held && ditahan != null;
    return kurang && akhir != null && akhir > ditahan ? akhir - ditahan : 0;
  }

  /// Dana digital yang kembali ke pelanggan: semuanya bila batal, sisanya
  /// bila harga final lebih kecil dari yang ditahan.
  int get danaKembali {
    final ditahan = danaDitahan ?? 0;
    if (statusBayar == StatusBayar.refunded) return ditahan;
    final akhir = finalPrice;
    final adaSisa = sudahDibayar && akhir != null && ditahan > akhir;
    return adaSisa ? ditahan - akhir : 0;
  }

  LatLng get titikJemput => LatLng(pickupLat, pickupLng);

  LatLng? get titikTujuan {
    final lat = dropoffLat, lng = dropoffLng;
    return lat == null || lng == null ? null : LatLng(lat, lng);
  }

  /// Titik yang sedang dituju mitra: tempat jemput, lalu (Derek yang sudah
  /// memuat kendaraan) tujuan pengantaran.
  LatLng get titikDituju => status == OrderStatus.inProgress
      ? titikTujuan ?? titikJemput
      : titikJemput;

  /// "Motor • Ban bocor". Paket Derek sudah menyebut jenis kendaraannya.
  String get judulLengkap {
    final jenis = jenisKendaraan;
    return jenis == null || derek ? judul : '${jenis.label} • $judul';
  }

  /// Sebutan mitra untuk pelanggan (ALUR.md bagian 4: pakai kata spesifik).
  String get sebutanMitra => derek ? 'Derek' : 'Montir';

  /// Label status sesuai jenis layanan (ALUR.md bagian 5).
  String get labelStatus => status.labelUntuk(serviceType);

  /// Servis Berkala yang ditolak atau tidak dijawab mitra, dan jadwalnya belum
  /// lewat: pelanggan masih bisa memilih mitra lain untuk waktu yang sama.
  bool perluMitraLain(DateTime sekarang) =>
      serviceType == ServiceType.routine &&
      status == OrderStatus.cancelled &&
      (cancelReason == CancelReason.partnerDeclined ||
          cancelReason == CancelReason.noPartner) &&
      (scheduledAt?.isAfter(sekarang) ?? false);

  /// Servis Berkala yang masih menunggu konfirmasi atau menunggu harinya.
  /// Belum ada yang bergerak, jadi tidak menghalangi pesanan Darurat.
  bool get menungguJadwal =>
      serviceType == ServiceType.routine &&
      (status == OrderStatus.searching || status == OrderStatus.accepted);

  /// Masih `searching` tetapi batas waktu jawabnya sudah lewat.
  bool kedaluwarsa(DateTime sekarang) {
    final batas = searchExpiresAt;
    return status == OrderStatus.searching &&
        batas != null &&
        !batas.isAfter(sekarang);
  }

  /// Estimasi pendapatan bersih mitra (90%) dari estimasi harga, atau dari
  /// biaya cek bila kendaraan jadi diderek.
  int? get estimasiPendapatanMitra {
    final harga = derekDisetujui ? biayaCek : estimatedPrice;
    return harga == null ? null : pendapatanBersih(harga);
  }

  /// Harga final berbeda > 20% dari estimasi: pelanggan diberi catatan.
  bool get hargaJauhDariEstimasi {
    final est = estimatedPrice, fin = finalPrice;
    if (est == null || fin == null || est == 0 || derekDisetujui) return false;
    return (fin - est).abs() / est > 0.2;
  }

  /// Salinan dengan info relasi dari [lama] bila baris ini tidak membawanya
  /// (mis. pembaruan realtime).
  Order lengkapiDari(Order lama) {
    if (lama.id != id || !relasi.kosong) return this;
    return _salin(relasi: lama.relasi);
  }

  Order _salin({required RelasiOrder relasi}) => Order(
    id: id,
    customerId: customerId,
    partnerId: partnerId,
    vehicleId: vehicleId,
    serviceType: serviceType,
    packageId: packageId,
    status: status,
    pickupLat: pickupLat,
    pickupLng: pickupLng,
    pickupAddress: pickupAddress,
    dropoffLat: dropoffLat,
    dropoffLng: dropoffLng,
    dropoffAddress: dropoffAddress,
    scheduledAt: scheduledAt,
    issueCategory: issueCategory,
    issueDescription: issueDescription,
    issuePhotoPath: issuePhotoPath,
    proofPhotoPath: proofPhotoPath,
    odometerKm: odometerKm,
    distanceKm: distanceKm,
    estimatedPrice: estimatedPrice,
    finalPrice: finalPrice,
    platformFee: platformFee,
    partnerEarning: partnerEarning,
    paymentMethod: paymentMethod,
    statusBayar: statusBayar,
    danaDitahan: danaDitahan,
    searchExpiresAt: searchExpiresAt,
    cancelReason: cancelReason,
    cancelNote: cancelNote,
    saranDerek: saranDerek,
    ajuanHarga: ajuanHarga,
    asalDerekId: asalDerekId,
    createdAt: createdAt,
    acceptedAt: acceptedAt,
    completedAt: completedAt,
    relasi: relasi,
  );

  /// Salinan dengan penanda ulasan sudah dikirim.
  Order denganUlasan() => _salin(relasi: relasi.denganUlasan());

  factory Order.fromMap(Map<String, dynamic> map) {
    return Order(
      id: map['id'] as String,
      customerId: map['customer_id'] as String,
      partnerId: map['partner_id'] as String?,
      vehicleId: map['vehicle_id'] as String?,
      serviceType: ServiceType.dari(map['service_type'] as String),
      packageId: map['package_id'] as String,
      status: OrderStatus.dari(map['status'] as String),
      pickupLat: (map['pickup_lat'] as num).toDouble(),
      pickupLng: (map['pickup_lng'] as num).toDouble(),
      pickupAddress: map['pickup_address'] as String?,
      dropoffLat: angkaDb(map['dropoff_lat']),
      dropoffLng: angkaDb(map['dropoff_lng']),
      dropoffAddress: map['dropoff_address'] as String?,
      scheduledAt: _waktu(map['scheduled_at']),
      issueCategory: map['issue_category'] as String?,
      issueDescription: map['issue_description'] as String?,
      issuePhotoPath: map['issue_photo_path'] as String?,
      proofPhotoPath: map['proof_photo_path'] as String?,
      odometerKm: map['odometer_km'] as int?,
      // numeric dari Postgres bisa datang sebagai int, double, atau string.
      distanceKm: angkaDb(map['distance_km']),
      estimatedPrice: map['estimated_price'] as int?,
      finalPrice: map['final_price'] as int?,
      platformFee: map['platform_fee'] as int?,
      partnerEarning: map['partner_earning'] as int?,
      paymentMethod: switch (map['payment_method']) {
        'cash' => PaymentMethod.cash,
        'digital' => PaymentMethod.digital,
        _ => null,
      },
      statusBayar: StatusBayar.dari(map['payment_status']),
      danaDitahan: map['held_amount'] as int?,
      searchExpiresAt: _waktu(map['search_expires_at']),
      cancelReason: switch (map['cancel_reason']) {
        'customer' => CancelReason.customer,
        'no_partner' => CancelReason.noPartner,
        'partner_declined' => CancelReason.partnerDeclined,
        _ => null,
      },
      cancelNote: map['cancel_note'] as String?,
      saranDerek: SaranDerek.dari(map),
      ajuanHarga: AjuanHarga.dari(map),
      asalDerekId: map['escalated_from_order_id'] as String?,
      createdAt: _waktu(map['created_at']) ?? DateTime.now(),
      acceptedAt: _waktu(map['accepted_at']),
      completedAt: _waktu(map['completed_at']),
      relasi: RelasiOrder.fromMap(map),
    );
  }

  static DateTime? _waktu(Object? nilai) =>
      nilai is String ? DateTime.parse(nilai).toLocal() : null;
}

/// numeric dari Postgres bisa datang sebagai int, double, atau string.
double? angkaDb(Object? nilai) => switch (nilai) {
  num n => n.toDouble(),
  String s => double.tryParse(s),
  _ => null,
};

/// Info pesanan dari tabel lain lewat embed PostgREST. RLS menentukan apa
/// yang terbaca: mitra baru melihat nama & HP pelanggan setelah menerima order.
class RelasiOrder {
  const RelasiOrder({
    this.namaPaket,
    this.jenisKendaraan,
    this.namaKendaraan,
    this.platNomor,
    this.namaPelanggan,
    this.hpPelanggan,
    this.namaMitra,
    this.hpMitra,
    this.ratingMitra,
    this.tipeMitra,
    this.punyaUlasan = false,
  });

  final String? namaPaket;
  final VehicleType? jenisKendaraan;
  final String? namaKendaraan;
  final String? platNomor;
  final String? namaPelanggan;
  final String? hpPelanggan;
  final String? namaMitra;
  final String? hpMitra;
  final double? ratingMitra;
  final PartnerType? tipeMitra;
  final bool punyaUlasan;

  bool get kosong => namaPaket == null;

  RelasiOrder denganUlasan() => RelasiOrder(
    namaPaket: namaPaket,
    jenisKendaraan: jenisKendaraan,
    namaKendaraan: namaKendaraan,
    platNomor: platNomor,
    namaPelanggan: namaPelanggan,
    hpPelanggan: hpPelanggan,
    namaMitra: namaMitra,
    hpMitra: hpMitra,
    ratingMitra: ratingMitra,
    tipeMitra: tipeMitra,
    punyaUlasan: true,
  );

  factory RelasiOrder.fromMap(Map<String, dynamic> map) {
    final paket = map['service_catalog'];
    final kendaraan = map['vehicles'];
    final pelanggan = map['pelanggan'];
    final mitra = map['mitra'];
    final ulasan = map['reviews'];
    return RelasiOrder(
      namaPaket: paket is Map ? paket['name'] as String? : null,
      jenisKendaraan: paket is Map && paket['vehicle_type'] is String
          ? VehicleType.dari(paket['vehicle_type'] as String)
          : null,
      namaKendaraan: kendaraan is Map
          ? '${kendaraan['brand']} ${kendaraan['model']}'
          : null,
      platNomor: kendaraan is Map ? kendaraan['plate_number'] as String? : null,
      // Profil lawan order tertutup 7 hari setelah order berakhir; namanya
      // tetap ada di pesanan untuk riwayat dan invoice.
      namaPelanggan:
          (pelanggan is Map ? pelanggan['full_name'] as String? : null) ??
          map['customer_name'] as String?,
      hpPelanggan: pelanggan is Map ? pelanggan['phone'] as String? : null,
      namaMitra:
          (mitra is Map ? mitra['full_name'] as String? : null) ??
          map['partner_name'] as String?,
      hpMitra: mitra is Map ? mitra['phone'] as String? : null,
      ratingMitra: mitra is Map ? angkaDb(mitra['rating_avg']) : null,
      tipeMitra: mitra is Map && mitra['partner_type'] is String
          ? PartnerType.values.byName(mitra['partner_type'] as String)
          : null,
      // Satu ulasan per order (order_id unik): PostgREST mengirim objek,
      // versi lama mengirim list.
      punyaUlasan: switch (ulasan) {
        Map _ => true,
        List l => l.isNotEmpty,
        _ => false,
      },
    );
  }
}
