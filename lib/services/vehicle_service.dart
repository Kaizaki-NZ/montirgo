import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vehicle.dart';

/// Kendaraan di Garasi pelanggan. RLS hanya mengizinkan pemilik mengelola
/// kendaraannya sendiri.
class VehicleService {
  VehicleService(this._client);

  final SupabaseClient _client;

  String get _idSaya => _client.auth.currentUser!.id;

  /// Kendaraan milik pengguna beserta odometer servis terakhirnya, kendaraan
  /// utama dulu. Odometer yang gagal dimuat tidak menggagalkan daftarnya.
  Future<List<Vehicle>> milikSaya() async {
    final odometer = _odometerTerakhir().catchError((_) => <String, int>{});
    final baris = await _client
        .from('vehicles')
        .select()
        .order('is_primary', ascending: false)
        .order('created_at', ascending: true); // bawaan supabase-dart: menurun
    final km = await odometer;
    return [
      for (final b in baris) Vehicle.fromMap(b, odometerTerakhir: km[b['id']]),
    ];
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
}
