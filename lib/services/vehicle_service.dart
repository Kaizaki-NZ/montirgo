import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catatan_servis.dart';
import '../models/vehicle.dart';

/// Kendaraan di Garasi pelanggan. RLS hanya mengizinkan pemilik mengelola
/// kendaraannya sendiri.
class VehicleService {
  VehicleService(this._client);

  final SupabaseClient _client;

  String get _idSaya => _client.auth.currentUser!.id;

  /// Kendaraan milik pengguna beserta catatan servis terakhirnya, kendaraan
  /// utama dulu. Catatan yang gagal dimuat tidak menggagalkan daftarnya.
  Future<List<Vehicle>> milikSaya() async {
    final odometer = _odometerTerakhir().catchError((_) => <String, int>{});
    final catatan = _catatanServis().catchError(
      (_) => <String, List<CatatanServis>>{},
    );
    final baris = await _client
        .from('vehicles')
        .select()
        .order('is_primary', ascending: false)
        .order('created_at', ascending: true); // bawaan supabase-dart: menurun
    final km = await odometer;
    final servis = await catatan;
    return [
      for (final b in baris)
        Vehicle.fromMap(
          b,
          odometerTerakhir: [
            ?km[b['id']],
            for (final c in servis[b['id']] ?? const <CatatanServis>[]) c.km,
          ].fold<int?>(null, (a, n) => a == null || n > a ? n : a),
          catatanServis: servis[b['id']] ?? const [],
        ),
    ];
  }

  /// Km servis terakhir di luar MontirGo, diisi pelanggan. [km] null =
  /// isiannya dihapus; [paketId] null = semua paket. Paket yang sudah tercatat
  /// dari servis selesai tidak berubah.
  Future<void> simpanServisTerakhir(
    String kendaraanId, {
    required int? km,
    DateTime? tanggal,
    String? paketId,
  }) async {
    await _client.rpc<void>(
      'set_last_service',
      params: {
        'p_vehicle_id': kendaraanId,
        'p_km': km,
        'p_date': tanggal?.toIso8601String().substring(0, 10),
        'p_catalog_id': paketId,
      },
    );
  }

  /// Menyimpan kendaraan baru. Kendaraan utama hanya boleh satu, jadi yang
  /// lain dilepas dulu bila kendaraan ini dijadikan utama.
  Future<Vehicle> tambah(DataKendaraan data) async {
    if (data.isPrimary) await _lepasUtama();
    final baris = await _client
        .from('vehicles')
        .insert({...data.keMap(), 'user_id': _idSaya})
        .select()
        .single();
    return Vehicle.fromMap(baris);
  }

  Future<Vehicle> ubah(String id, DataKendaraan data) async {
    if (data.isPrimary) await _lepasUtama(kecuali: id);
    final baris = await _client
        .from('vehicles')
        .update(data.keMap())
        .eq('id', id)
        .select()
        .single();
    return Vehicle.fromMap(baris);
  }

  /// Menghapus kendaraan. Pesanan lama tetap ada (vehicle_id jadi kosong).
  Future<void> hapus(String id) async {
    await _client.from('vehicles').delete().eq('id', id);
  }

  Future<void> _lepasUtama({String? kecuali}) async {
    var kueri = _client
        .from('vehicles')
        .update({'is_primary': false})
        .eq('user_id', _idSaya)
        .eq('is_primary', true);
    if (kecuali != null) kueri = kueri.neq('id', kecuali);
    await kueri;
  }

  /// Odometer servis terakhir per kendaraan (km), dari pesanan dan servis
  /// dealer selesai yang mencatat odometer.
  Future<Map<String, int>> _odometerTerakhir() async {
    final baris = await Future.wait([
      for (final tabel in ['orders', 'dealer_bookings'])
        _client
            .from(tabel)
            .select('vehicle_id, odometer_km')
            .eq('status', 'completed')
            .not('vehicle_id', 'is', null)
            .not('odometer_km', 'is', null),
    ]);
    final hasil = <String, int>{};
    for (final b in baris.expand((b) => b)) {
      final id = b['vehicle_id'] as String;
      final km = (b['odometer_km'] as num).toInt();
      if (km > (hasil[id] ?? -1)) hasil[id] = km;
    }
    return hasil;
  }

  /// Catatan servis per kendaraan. Kendaraan yang jenisnya pernah diganti bisa
  /// masih punya catatan paket jenis lama; itu dilewati.
  Future<Map<String, List<CatatanServis>>> _catatanServis() async {
    final baris = await _client
        .from('maintenance_reminders')
        .select(
          'vehicle_id, catalog_id, last_service_km, last_service_date, '
          'is_manual, vehicles!inner(type), '
          'service_catalog!inner(name, vehicle_type, interval_km)',
        )
        .not('service_catalog.interval_km', 'is', null);
    final hasil = <String, List<CatatanServis>>{};
    for (final b in baris) {
      if (b['vehicles']['type'] != b['service_catalog']['vehicle_type']) {
        continue;
      }
      (hasil[b['vehicle_id'] as String] ??= []).add(CatatanServis.fromMap(b));
    }
    return hasil;
  }
}
