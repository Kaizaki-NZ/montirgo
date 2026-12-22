import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile.dart';

/// Membaca dan mengubah tabel `profiles`. RLS di database memastikan
/// pengguna hanya bisa membaca profilnya sendiri (dan lawan ordernya).
class ProfileService {
  ProfileService(this._client);

  final SupabaseClient _client;

  Future<Profile> ambil(String userId) async {
    final baris = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();
    return Profile.fromMap(baris);
  }
}
