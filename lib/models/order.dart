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

  /// Pesanan masih berjalan (tampil di kartu Pesanan Aktif).
  bool get aktif =>
      this != OrderStatus.completed && this != OrderStatus.cancelled;
}

/// Alasan batal, sama dengan kolom cancel_reason.
enum CancelReason { customer, noPartner, partnerDeclined }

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
    this.issueCategory,
    this.issueDescription,
    this.issuePhotoPath,
    this.distanceKm,
    this.estimatedPrice,
    this.finalPrice,
    this.searchExpiresAt,
    this.cancelReason,
    this.cancelNote,
    this.namaPaket,
    this.jenisKendaraan,
    this.namaKendaraan,
    this.completedAt,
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
  final String? issueCategory;
  final String? issueDescription;
  final String? issuePhotoPath;
  final double? distanceKm;
  final int? estimatedPrice;
  final int? finalPrice;
  final DateTime? searchExpiresAt;
  final CancelReason? cancelReason;
  final String? cancelNote;
  final DateTime createdAt;
  final DateTime? completedAt;

  /// Dari relasi service_catalog / vehicles (hanya ada bila di-select
  /// dengan embed; baris realtime tidak membawanya).
  final String? namaPaket;
  final VehicleType? jenisKendaraan;
  final String? namaKendaraan;

  /// Judul singkat: kendala yang dipilih, atau nama paket.
  String get judul => issueCategory ?? namaPaket ?? serviceType.label;

  /// Salinan dengan info relasi dari [lama] bila baris ini tidak membawanya
  /// (mis. pembaruan realtime).
  Order lengkapiDari(Order lama) {
    if (namaPaket != null || lama.id != id) return this;
    return Order(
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
      issueCategory: issueCategory,
      issueDescription: issueDescription,
      issuePhotoPath: issuePhotoPath,
      distanceKm: distanceKm,
      estimatedPrice: estimatedPrice,
      finalPrice: finalPrice,
      searchExpiresAt: searchExpiresAt,
      cancelReason: cancelReason,
      cancelNote: cancelNote,
      createdAt: createdAt,
      completedAt: completedAt,
      namaPaket: lama.namaPaket,
      jenisKendaraan: lama.jenisKendaraan,
      namaKendaraan: lama.namaKendaraan,
    );
  }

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
      issueCategory: map['issue_category'] as String?,
      issueDescription: map['issue_description'] as String?,
      issuePhotoPath: map['issue_photo_path'] as String?,
      // numeric dari Postgres bisa datang sebagai int, double, atau string.
      distanceKm: _angka(map['distance_km']),
      estimatedPrice: map['estimated_price'] as int?,
      finalPrice: map['final_price'] as int?,
      searchExpiresAt: _waktu(map['search_expires_at']),
      cancelReason: switch (map['cancel_reason']) {
        'customer' => CancelReason.customer,
        'no_partner' => CancelReason.noPartner,
        'partner_declined' => CancelReason.partnerDeclined,
        _ => null,
      },
      cancelNote: map['cancel_note'] as String?,
      createdAt: _waktu(map['created_at']) ?? DateTime.now(),
      completedAt: _waktu(map['completed_at']),
      namaPaket: switch (map['service_catalog']) {
        Map m => m['name'] as String?,
        _ => null,
      },
      jenisKendaraan: switch (map['service_catalog']) {
        Map m when m['vehicle_type'] is String => VehicleType.dari(
          m['vehicle_type'] as String,
        ),
        _ => null,
      },
      namaKendaraan: switch (map['vehicles']) {
        Map m => '${m['brand']} ${m['model']}',
        _ => null,
      },
    );
  }

  static double? _angka(Object? nilai) => switch (nilai) {
    num n => n.toDouble(),
    String s => double.tryParse(s),
    _ => null,
  };

  static DateTime? _waktu(Object? nilai) =>
      nilai is String ? DateTime.parse(nilai).toLocal() : null;
}
