import 'vehicle.dart';

/// Peran akun. Sama dengan enum `user_role` di supabase/schema.sql.
enum UserRole { customer, partner, admin }

/// Tipe mitra. Sama dengan enum `partner_type`.
enum PartnerType {
  montir('Montir'),
  bengkel('Bengkel'),
  towing('Derek');

  const PartnerType(this.label);

  /// Teks di UI (ALUR.md: "Derek", bukan "Towing").
  final String label;
}

/// Status verifikasi mitra. Sama dengan enum `verification_status`.
enum VerificationStatus { draft, pendingVerification, needsRevision, verified, rejected, suspended }

/// Satu baris tabel `profiles`. Ditulis tangan dengan fromMap (tanpa code generation)
/// supaya mudah dijelaskan.
class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.role,
    this.phone,
    this.partnerType,
    this.avatarUrl,
    this.isOnline = false,
    this.isDemo = false,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.verificationStatus,
    this.isProbation = false,
    this.serviceRadiusKm = 10,
    this.vehicleTypes = const {VehicleType.motor, VehicleType.mobil},
  });

  final String id;
  final String fullName;
  final UserRole role;
  final String? phone;
  final PartnerType? partnerType;
  final String? avatarUrl;
  final bool isOnline;
  final bool isDemo;
  final double ratingAvg;
  final int ratingCount;
  final VerificationStatus? verificationStatus;
  final bool isProbation;

  /// Radius kerja mitra (km, 3–20) dan jenis kendaraan yang dilayani.
  final int serviceRadiusKm;
  final Set<VehicleType> vehicleTypes;

  bool get isVerifiedPartner =>
      role == UserRole.partner && verificationStatus == VerificationStatus.verified;

  /// Profil yang sama dengan radius kerja dan jenis kendaraan baru.
  Profile denganLayanan({
    required int radiusKm,
    required Set<VehicleType> kendaraan,
    bool? percobaan,
  }) => Profile(
    id: id,
    fullName: fullName,
    role: role,
    phone: phone,
    partnerType: partnerType,
    avatarUrl: avatarUrl,
    isOnline: isOnline,
    isDemo: isDemo,
    ratingAvg: ratingAvg,
    ratingCount: ratingCount,
    verificationStatus: verificationStatus,
    isProbation: percobaan ?? isProbation,
    serviceRadiusKm: radiusKm,
    vehicleTypes: kendaraan,
  );

  /// Profil yang sama dengan aturan masa percobaan (untuk mitra yang belum
  /// terverifikasi saat memilih layanan).
  Profile dalamPercobaan() => denganLayanan(
    radiusKm: serviceRadiusKm,
    kendaraan: vehicleTypes,
    percobaan: true,
  );

  /// Nama depan untuk sapaan ("Halo, Rina").
  String get firstName {
    final nama = fullName.trim();
    if (nama.isEmpty) return '';
    return nama.split(RegExp(r'\s+')).first;
  }

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      fullName: (map['full_name'] as String?) ?? '',
      phone: map['phone'] as String?,
      role: UserRole.values.byName(map['role'] as String),
      partnerType: map['partner_type'] == null
          ? null
          : PartnerType.values.byName(map['partner_type'] as String),
      avatarUrl: map['avatar_url'] as String?,
      isOnline: (map['is_online'] as bool?) ?? false,
      isDemo: (map['is_demo'] as bool?) ?? false,
      ratingAvg: (map['rating_avg'] as num?)?.toDouble() ?? 0,
      ratingCount: (map['rating_count'] as int?) ?? 0,
      verificationStatus: _statusDariDb(map['verification_status'] as String?),
      isProbation: (map['is_probation'] as bool?) ?? false,
      serviceRadiusKm: (map['service_radius_km'] as int?) ?? 10,
      vehicleTypes: switch (map['vehicle_types']) {
        List l => {for (final v in l) VehicleType.dari(v as String)},
        _ => const {VehicleType.motor, VehicleType.mobil},
      },
    );
  }

  /// Database memakai snake_case ('pending_verification'), Dart memakai camelCase.
  static VerificationStatus? _statusDariDb(String? nilai) {
    switch (nilai) {
      case null:
        return null;
      case 'pending_verification':
        return VerificationStatus.pendingVerification;
      case 'needs_revision':
        return VerificationStatus.needsRevision;
      default:
        return VerificationStatus.values.byName(nilai);
    }
  }
}
