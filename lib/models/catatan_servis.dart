import 'service_package.dart';

/// Servis terakhir satu paket pada satu kendaraan (maintenance_reminders).
/// Pengingat cukup berupa target km; tidak ada hitung mundur hari maupun
/// perkiraan km (desain teknis 3.7).
class CatatanServis {
  const CatatanServis({
    required this.paketId,
    required this.namaPaket,
    required this.intervalKm,
    required this.km,
    this.tanggal,
    this.diisiSendiri = false,
  });

  final String paketId;

  /// "Ganti oli", tanpa keterangan jenis kendaraan.
  final String namaPaket;
  final int intervalKm;

  /// Odometer saat servis terakhir.
  final int km;

  /// Null bila pelanggan tidak ingat tanggalnya.
  final DateTime? tanggal;

  /// Diisi pelanggan, bukan dari servis selesai: masih boleh diubah.
  final bool diisiSendiri;

  /// 12.450 + 2.000 = 14.450 km.
  int get targetKm => km + intervalKm;

  /// Odometer yang tercatat sudah mencapai targetnya. Hanya dari angka yang
  /// benar-benar dicatat saat servis lain, bukan perkiraan.
  bool sudahWaktunya(int? odometer) => odometer != null && odometer >= targetKm;

  /// Baris maintenance_reminders beserta service_catalog-nya.
  factory CatatanServis.fromMap(Map<String, dynamic> map) {
    final paket = map['service_catalog'] as Map;
    final tanggal = map['last_service_date'] as String?;
    return CatatanServis(
      paketId: map['catalog_id'] as String,
      namaPaket: tanpaJenisKendaraan(paket['name'] as String),
      intervalKm: paket['interval_km'] as int,
      km: map['last_service_km'] as int,
      tanggal: tanggal == null ? null : DateTime.parse(tanggal),
      diisiSendiri: (map['is_manual'] as bool?) ?? false,
    );
  }
}
