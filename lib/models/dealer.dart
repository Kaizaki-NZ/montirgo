import 'package:latlong2/latlong.dart';

import 'vehicle.dart';

/// Jam dealer selalu WIB, apa pun zona waktu HP. Hasilnya DateTime biasa yang
/// angka jamnya WIB, supaya bisa langsung dipakai fungsi format.
DateTime keWib(DateTime waktu) {
  final w = waktu.toUtc().add(const Duration(hours: 7));
  return DateTime(w.year, w.month, w.day, w.hour, w.minute);
}

/// Dealer resmi contoh (tabel dealers, simulasi).
class Dealer {
  const Dealer({
    required this.id,
    required this.nama,
    required this.merek,
    required this.alamat,
    required this.lokasi,
    required this.rating,
    required this.bisaKeRumah,
    required this.biayaKunjungan,
    required this.hargaReguler,
    required this.estimasiSukuCadang,
    this.jarakKm,
    this.slotTerdekat,
  });

  final String id;
  final String nama;
  final String merek;
  final String alamat;
  final LatLng lokasi;
  final double rating;
  final bool bisaKeRumah;
  final int biayaKunjungan;
  final int hargaReguler;
  final int estimasiSukuCadang;

  /// Hanya terisi dari pencarian dealer terdekat.
  final double? jarakKm;
  final DateTime? slotTerdekat;

  factory Dealer.fromMap(Map<String, dynamic> map) {
    final slot = map['next_slot'] as String?;
    return Dealer(
      id: map['id'] as String,
      nama: map['name'] as String,
      merek: map['brand'] as String,
      alamat: map['address'] as String,
      lokasi: LatLng(
        (map['lat'] as num).toDouble(),
        (map['lng'] as num).toDouble(),
      ),
      rating: (map['rating'] as num).toDouble(),
      bisaKeRumah: map['offers_home_service'] as bool,
      biayaKunjungan: map['home_service_fee'] as int,
      hargaReguler: map['regular_price'] as int,
      estimasiSukuCadang: map['est_parts_price'] as int,
      jarakKm: (map['distance_km'] as num?)?.toDouble(),
      slotTerdekat: slot == null ? null : DateTime.parse(slot),
    );
  }
}

/// Satu jam yang bisa dipesan di dealer.
class SlotDealer {
  const SlotDealer(this.mulai, {this.penuh = false});

  final DateTime mulai;
  final bool penuh;
}

/// Tempat servis, sama dengan enum dealer_service_mode di database.
enum ModeDealer {
  diDealer('at_dealer', 'Datang ke Dealer'),
  keRumah('home_visit', 'Servis ke Rumah');

  const ModeDealer(this.kode, this.label);

  final String kode;
  final String label;
}

/// Status booking, sama dengan enum dealer_booking_status di database.
enum StatusDealer {
  dikonfirmasi('confirmed', 'Dikonfirmasi'),
  diterima('vehicle_received', 'Kendaraan Diterima'),
  dikerjakan('in_progress', 'Dikerjakan'),
  selesai('completed', 'Selesai'),
  dibatalkan('cancelled', 'Dibatalkan');

  const StatusDealer(this.kode, this.label);

  final String kode;
  final String label;

  bool get berjalan => this != selesai && this != dibatalkan;

  /// Empat tahap di tiket, berurutan.
  static const tahap = [dikonfirmasi, diterima, dikerjakan, selesai];
}

/// Booking servis di dealer (tabel dealer_bookings).
class BookingDealer {
  const BookingDealer({
    required this.id,
    required this.kode,
    required this.dealer,
    required this.mode,
    required this.jadwal,
    required this.biayaJasa,
    required this.biayaKunjungan,
    required this.estimasiSukuCadang,
    required this.status,
    required this.dibuat,
    this.kendaraanId,
    this.namaKendaraan,
    this.platNomor,
    this.jenisKendaraan,
    this.nomorGratis,
    this.catatan,
    this.alamatKunjungan,
    this.alasanBatal,
    this.odometerKm,
    this.diperbarui,
  });

  final String id;
  final String kode;
  final Dealer dealer;
  final ModeDealer mode;
  final DateTime jadwal;
  final int biayaJasa;
  final int biayaKunjungan;
  final int estimasiSukuCadang;
  final StatusDealer status;
  final DateTime dibuat;

  /// Null bila kendaraannya sudah dihapus dari Garasi.
  final String? kendaraanId;
  final String? namaKendaraan;
  final String? platNomor;
  final VehicleType? jenisKendaraan;

  /// Jatah servis gratis ke berapa; null = Reguler.
  final int? nomorGratis;
  final String? catatan;
  final String? alamatKunjungan;
  final String? alasanBatal;
  final int? odometerKm;

  /// Perubahan status terakhir; untuk booking selesai = waktu selesainya.
  final DateTime? diperbarui;

  bool get keRumah => mode == ModeDealer.keRumah;

  String get namaPaket => nomorGratis == null
      ? 'Servis Berkala Reguler'
      : 'Servis Berkala ke-$nomorGratis (Gratis Jasa)';

  int get totalEstimasi => biayaJasa + biayaKunjungan + estimasiSukuCadang;

  factory BookingDealer.fromMap(Map<String, dynamic> map) {
    final kendaraan = map['vehicles'] as Map?;
    return BookingDealer(
      id: map['id'] as String,
      kode: map['booking_code'] as String,
      dealer: Dealer.fromMap(Map<String, dynamic>.from(map['dealers'] as Map)),
      mode: ModeDealer.values.firstWhere((m) => m.kode == map['mode']),
      jadwal: DateTime.parse(map['scheduled_at'] as String),
      biayaJasa: map['service_fee'] as int,
      biayaKunjungan: map['home_service_fee'] as int,
      estimasiSukuCadang: map['est_parts_price'] as int,
      status: StatusDealer.values.firstWhere((s) => s.kode == map['status']),
      dibuat: DateTime.parse(map['created_at'] as String),
      kendaraanId: map['vehicle_id'] as String?,
      namaKendaraan: kendaraan == null
          ? null
          : '${kendaraan['brand']} ${kendaraan['model']}',
      platNomor: kendaraan?['plate_number'] as String?,
      jenisKendaraan: kendaraan == null
          ? null
          : VehicleType.dari(kendaraan['type'] as String),
      nomorGratis: map['free_service_number'] as int?,
      catatan: map['notes'] as String?,
      alamatKunjungan: map['visit_address'] as String?,
      alasanBatal: map['cancel_reason'] as String?,
      odometerKm: map['odometer_km'] as int?,
      diperbarui: DateTime.tryParse(map['updated_at'] as String? ?? ''),
    );
  }
}

/// Isian layar 43 yang siap dikirim.
class PermintaanDealer {
  const PermintaanDealer({
    required this.dealer,
    required this.kendaraan,
    required this.mode,
    required this.gratis,
    required this.jadwal,
    required this.lokasi,
    this.alamat,
    this.catatan,
  });

  final Dealer dealer;
  final Vehicle kendaraan;
  final ModeDealer mode;
  final bool gratis;
  final DateTime jadwal;

  /// Lokasi kunjungan; hanya dikirim untuk Servis ke Rumah.
  final LatLng lokasi;
  final String? alamat;
  final String? catatan;
}
