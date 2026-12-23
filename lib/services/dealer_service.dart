import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/dealer.dart';

/// Servis di Dealer Resmi (simulasi). Booking hanya diubah lewat RPC di
/// database; aplikasi cukup membaca tabelnya.
class DealerService {
  DealerService(this._client);

  final SupabaseClient _client;

  static const _kolom =
      '*, dealers(*), vehicles(type, brand, model, plate_number)';

  /// Dealer yang melayani merek kendaraan ini, terdekat dulu.
  Future<List<Dealer>> terdekat(String kendaraanId, LatLng lokasi) async {
    final baris = await _client.rpc(
      'nearby_dealers',
      params: {
        'p_vehicle_id': kendaraanId,
        'p_lat': lokasi.latitude,
        'p_lng': lokasi.longitude,
      },
    );
    return [
      for (final b in baris as List)
        Dealer.fromMap(Map<String, dynamic>.from(b as Map)),
    ];
  }

  /// Jam yang masih bisa dipesan pada [tanggal] (tanggal WIB).
  Future<List<SlotDealer>> slot(String dealerId, DateTime tanggal) async {
    String dua(int n) => n.toString().padLeft(2, '0');
    final baris = await _client.rpc(
      'dealer_slots',
      params: {
        'p_dealer_id': dealerId,
        'p_date': '${tanggal.year}-${dua(tanggal.month)}-${dua(tanggal.day)}',
      },
    );
    return [
      for (final b in baris as List)
        SlotDealer(
          DateTime.parse(b['starts_at'] as String),
          penuh: b['is_full'] as bool,
        ),
    ];
  }

  Future<BookingDealer> buat(PermintaanDealer p) {
    final keRumah = p.mode == ModeDealer.keRumah;
    return _jalankan('create_dealer_booking', {
      'p_dealer_id': p.dealer.id,
      'p_vehicle_id': p.kendaraan.id,
      'p_mode': p.mode.kode,
      'p_is_free_service': p.gratis,
      'p_scheduled_at': p.jadwal.toUtc().toIso8601String(),
      'p_notes': p.catatan,
      if (keRumah) 'p_visit_lat': p.lokasi.latitude,
      if (keRumah) 'p_visit_lng': p.lokasi.longitude,
      if (keRumah) 'p_visit_address': p.alamat,
    });
  }

  Future<BookingDealer> ubahJadwal(String id, DateTime jadwal) => _jalankan(
    'reschedule_dealer_booking',
    {'p_booking_id': id, 'p_scheduled_at': jadwal.toUtc().toIso8601String()},
  );

  Future<BookingDealer> batalkan(String id, String alasan) => _jalankan(
    'cancel_dealer_booking',
    {'p_booking_id': id, 'p_reason': alasan},
  );

  /// Simulasi petugas dealer: maju satu tahap. [odometerKm] wajib saat selesai.
  Future<BookingDealer> lanjutkan(String id, {int? odometerKm}) => _jalankan(
    'advance_dealer_booking',
    {'p_booking_id': id, 'p_odometer_km': odometerKm},
  );

  /// Semua booking milik pengguna, terbaru dulu (tab Pesanan).
  Future<List<BookingDealer>> daftar() async {
    final baris = await _client
        .from('dealer_bookings')
        .select(_kolom)
        .order('created_at', ascending: false)
        .limit(50);
    return baris.map(BookingDealer.fromMap).toList();
  }

  /// Booking yang belum selesai, jadwal terdekat dulu.
  Future<List<BookingDealer>> berjalan() async {
    final baris = await _client
        .from('dealer_bookings')
        .select(_kolom)
        .inFilter('status', ['confirmed', 'vehicle_received', 'in_progress'])
        .order('scheduled_at', ascending: true);
    return baris.map(BookingDealer.fromMap).toList();
  }

  /// RPC mengembalikan baris booking saja; nama dealer dan kendaraannya
  /// diambil dengan membaca ulang.
  Future<BookingDealer> _jalankan(
    String fungsi,
    Map<String, dynamic> isi,
  ) async {
    final baris = await _client.rpc(fungsi, params: isi) as Map;
    final lengkap = await _client
        .from('dealer_bookings')
        .select(_kolom)
        .eq('id', baris['id'] as String)
        .single();
    return BookingDealer.fromMap(lengkap);
  }
}
