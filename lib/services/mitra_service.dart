import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
}
