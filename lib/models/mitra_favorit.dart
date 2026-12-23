import 'order.dart';
import 'profile.dart';

/// Satu baris RPC my_favorites: mitra langganan pelanggan. Tanpa nomor HP dan
/// lokasi, sama seperti layar Pilih Mitra.
class MitraFavorit {
  const MitraFavorit({
    required this.id,
    required this.nama,
    required this.tipe,
    this.rating = 0,
    this.jumlahUlasan = 0,
    this.tersedia = false,
  });

  final String id;
  final String nama;
  final PartnerType tipe;
  final double rating;
  final int jumlahUlasan;

  /// Sedang online dan masih terverifikasi.
  final bool tersedia;

  /// Darurat dan Derek dikirim ke mitra terdekat, jadi hanya mitra Servis
  /// Berkala yang bisa dipesan langsung.
  bool get bisaDipesan => tersedia && tipe != PartnerType.towing;

  factory MitraFavorit.fromMap(Map<String, dynamic> map) => MitraFavorit(
    id: map['id'] as String,
    nama: map['full_name'] as String,
    tipe: PartnerType.values.byName(map['partner_type'] as String),
    rating: angkaDb(map['rating_avg']) ?? 0,
    jumlahUlasan: (map['rating_count'] as num?)?.toInt() ?? 0,
    tersedia: map['is_available'] as bool? ?? false,
  );
}
