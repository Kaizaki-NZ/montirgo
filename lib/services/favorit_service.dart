import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/mitra_favorit.dart';

/// Mitra favorit (tabel favorites). Dibaca dan diubah lewat RPC.
class FavoritService {
  FavoritService(this._client);

  final SupabaseClient _client;

  /// Yang terakhir disimpan dulu.
  Future<List<MitraFavorit>> daftar() async {
    final baris = await _client.rpc('my_favorites') as List;
    return [
      for (final b in baris)
        MitraFavorit.fromMap(Map<String, dynamic>.from(b as Map)),
    ];
  }

  Future<void> ubah(String mitraId, {required bool favorit}) => _client.rpc(
    'set_favorite',
    params: {'p_partner_id': mitraId, 'p_favorite': favorit},
  );
}
