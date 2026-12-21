import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vehicle.dart';

/// Kendaraan di Garasi pelanggan. RLS hanya mengizinkan membaca milik sendiri.
class VehicleService {
  VehicleService(this._client);

  final SupabaseClient _client;

  /// Kendaraan milik pengguna, kendaraan utama dulu.
  Future<List<Vehicle>> milikSaya() async {
    final baris = await _client
        .from('vehicles')
        .select()
        .order('is_primary', ascending: false)
        .order('created_at', ascending: true); // bawaan supabase-dart: menurun
    return baris.map(Vehicle.fromMap).toList();
  }
}
