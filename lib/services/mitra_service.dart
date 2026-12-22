import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/vehicle.dart';

/// Data kerja mitra: status online, posisi terakhir, dan layanan yang
/// dikerjakan. Trigger database menolak online bila mitra belum verified.
class MitraService {
  MitraService(this._client);

  final SupabaseClient _client;

  /// Toggle "Siap Terima Order" (profiles.is_online).
  Future<void> aturOnline(String partnerId, {required bool online}) async {
    await _client
        .from('profiles')
        .update({'is_online': online})
        .eq('id', partnerId);
  }

  /// Posisi terakhir mitra online (partner_presence, privat). Dipakai
  /// database untuk menghitung jarak di RPC nearby_partners.
  Future<void> kirimPresence(String partnerId, LatLng posisi) async {
    await _client.from('partner_presence').upsert({
      'partner_id': partnerId,
      'lat': posisi.latitude,
      'lng': posisi.longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Id paket katalog yang dikerjakan mitra (layar 41 Layanan & Tarif).
  Future<Set<String>> layananSaya(String partnerId) async {
    final baris = await _client
        .from('partner_services')
        .select('catalog_id')
        .eq('partner_id', partnerId);
    return {for (final b in baris) b['catalog_id'] as String};
  }

  /// Menyimpan layanan, radius kerja, dan jenis kendaraan. Yang baru ditambah
  /// dulu sebelum yang lama dihapus, jadi bila koneksi putus di tengah jalan
  /// mitra tidak pernah kehilangan semua layanannya. Aman diulang.
  Future<void> simpanLayanan(
    String partnerId, {
    required Set<String> paket,
    required int radiusKm,
    required Set<VehicleType> kendaraan,
  }) async {
    await _client.from('partner_services').upsert([
      for (final id in paket) {'partner_id': partnerId, 'catalog_id': id},
    ], ignoreDuplicates: true);
    await _client
        .from('partner_services')
        .delete()
        .eq('partner_id', partnerId)
        .not('catalog_id', 'in', paket.toList());
    await _client
        .from('profiles')
        .update({
          'service_radius_km': radiusKm,
          'vehicle_types': [for (final v in kendaraan) v.name],
        })
        .eq('id', partnerId);
  }
}
