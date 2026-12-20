import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile.dart';

/// Masuk, daftar, dan keluar lewat Supabase Auth (email + kata sandi).
/// Isinya hanya pemanggilan Supabase; keputusan tampilan ada di AuthProvider.
class AuthService {
  AuthService(this._client);

  final SupabaseClient _client;

  /// Id pengguna yang sedang login, atau null.
  String? get userIdSaatIni => _client.auth.currentUser?.id;

  /// Berbunyi setiap kali pengguna masuk, keluar, atau sesinya diperbarui.
  /// Nilainya id pengguna yang login (null = sudah keluar).
  Stream<String?> get perubahanSesi =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.id);

  Future<void> masuk({required String email, required String kataSandi}) async {
    await _client.auth.signInWithPassword(email: email.trim(), password: kataSandi);
  }

  /// Membuat akun baru. Data di [data] dibaca trigger handle_new_user di
  /// database untuk membuat baris profiles (nama, HP, peran, tipe mitra).
  ///
  /// Mengembalikan false bila Supabase masih mewajibkan konfirmasi email
  /// (akun dibuat, tapi belum bisa langsung masuk).
  Future<bool> daftar({
    required String email,
    required String kataSandi,
    required String namaLengkap,
    required String noHp,
    required UserRole peran,
    PartnerType? tipeMitra,
  }) async {
    final hasil = await _client.auth.signUp(
      email: email.trim(),
      password: kataSandi,
      data: {
        'full_name': namaLengkap.trim(),
        'phone': noHp.trim(),
        'role': peran.name,
        if (peran == UserRole.partner && tipeMitra != null) 'partner_type': tipeMitra.name,
      },
    );
    return hasil.session != null;
  }

  Future<void> keluar() => _client.auth.signOut();
}
