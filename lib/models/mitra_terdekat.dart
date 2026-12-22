import 'order.dart';
import 'profile.dart';

/// Satu baris RPC nearby_partners: mitra online yang mengerjakan paket ini,
/// untuk layar 14 Pilih Mitra. Koordinat mitra sengaja tidak dikirim.
class MitraTerdekat {
  const MitraTerdekat({
    required this.id,
    required this.nama,
    required this.tipe,
    required this.jarakKm,
    this.rating = 0,
    this.jumlahUlasan = 0,
  });

  final String id;
  final String nama;
  final PartnerType tipe;

  /// Estimasi jarak jalan (Haversine × 1,3).
  final double jarakKm;
  final double rating;
  final int jumlahUlasan;

  factory MitraTerdekat.fromMap(Map<String, dynamic> map) => MitraTerdekat(
    id: map['id'] as String,
    nama: map['full_name'] as String,
    tipe: PartnerType.values.byName(map['partner_type'] as String),
    jarakKm: angkaDb(map['distance_km']) ?? 0,
    rating: angkaDb(map['rating_avg']) ?? 0,
    jumlahUlasan: (map['rating_count'] as num?)?.toInt() ?? 0,
  );
}
