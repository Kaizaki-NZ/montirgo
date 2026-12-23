/// Kunci Supabase dibaca saat build lewat --dart-define, BUKAN ditulis di kode
/// (repo ini publik). Contoh menjalankan:
///
///   flutter run --dart-define-from-file=env.json
///
/// env.json (masuk .gitignore) berisi:
///   {"SUPABASE_URL": "...", "SUPABASE_ANON_KEY": "...",
///    "DEMO_PASSWORD": "...", "MODE_DEMO": true}
/// Untuk rilis publik, dua baris terakhir tidak diisi (lihat README.md).
class Env {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Kata sandi akun Demo Pelanggan / Demo Mitra (bukan admin).
  static const String demoPassword = String.fromEnvironment('DEMO_PASSWORD');

  static bool get isSupabaseConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
