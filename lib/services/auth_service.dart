import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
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

  /// Berbunyi saat pengguna membuka tautan "Lupa kata sandi" dari emailnya.
  Stream<void> get pemulihanSandi => _client.auth.onAuthStateChange.where(
    (state) => state.event == AuthChangeEvent.passwordRecovery,
  );

  /// Alamat yang membuka aplikasi ini dari tautan email. Harus terdaftar di
  /// Supabase: Authentication → URL Configuration → Redirect URLs.
  static const tautanAplikasi = 'id.montirgo.montirgo://akun';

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
      emailRedirectTo: tautanAplikasi,
      data: {
        'full_name': namaLengkap.trim(),
        'phone': noHp.replaceAll(RegExp(r'[\s-]'), ''),
        // Layar Daftar mewajibkan persetujuan ini; waktunya dicatat database.
        'consent_version': kVersiKebijakan,
        'role': peran.name,
        if (peran == UserRole.partner && tipeMitra != null) 'partner_type': tipeMitra.name,
      },
    );
    return hasil.session != null;
  }

  Future<void> keluar() => _client.auth.signOut();

  /// Mengirim tautan ganti kata sandi. Supabase tidak memberi tahu apakah
  /// emailnya terdaftar, supaya daftar akun tidak bisa ditebak dari sini.
  Future<void> kirimTautanSandi(String email) => _client.auth
      .resetPasswordForEmail(email.trim(), redirectTo: tautanAplikasi);

  Future<void> gantiSandi(String baru) =>
      _client.auth.updateUser(UserAttributes(password: baru));

  /// Menghapus akun yang sedang login beserta data pribadinya. Foto dihapus
  /// lebih dulu lewat Storage, karena setelah akunnya hilang tidak ada lagi
  /// yang berhak menghapusnya. Bila gagal di tengah, aman diulang.
  Future<void> hapusAkun() async {
    final id = _client.auth.currentUser!.id;
    final halangan = await _client.rpc('delete_account_blocker') as String?;
    if (halangan != null) {
      throw PostgrestException(message: halangan, code: '22023');
    }

    final pesanan = await _client
        .from('orders')
        .select('issue_photo_path')
        .eq('customer_id', id)
        .not('issue_photo_path', 'is', null);
    final chat = await _client
        .from('messages')
        .select('photo_path')
        .eq('sender_id', id)
        .not('photo_path', 'is', null);
    await _hapusFoto('order-photos', [
      for (final b in pesanan) b['issue_photo_path'] as String,
      for (final b in chat) b['photo_path'] as String,
    ]);
    for (final bucket in ['partner-docs', 'avatars']) {
      final isi = await _client.storage.from(bucket).list(path: id);
      await _hapusFoto(bucket, [for (final f in isi) '$id/${f.name}']);
    }

    await _client.rpc('delete_my_account');
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Sesi di HP sudah dihapus; server boleh menolak karena akunnya hilang.
    }
  }

  Future<void> _hapusFoto(String bucket, List<String> path) async {
    if (path.isNotEmpty) await _client.storage.from(bucket).remove(path);
  }
}
