import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Menyimpan sesi login terenkripsi, bukan teks biasa di SharedPreferences.
/// Kuncinya dibuat dan disimpan Android Keystore (lihat MainActivity.kt), jadi
/// isi berkas yang tersalin dari HP tidak bisa dibuka di tempat lain.
///
/// Bila Keystore bermasalah, sesi hanya bertahan selama aplikasi terbuka:
/// pengguna perlu masuk lagi, tetapi aplikasi tidak gagal dibuka.
class SesiTerenkripsi extends LocalStorage {
  SesiTerenkripsi(this._prefs, {required String supabaseUrl})
    : _kunciLama =
          'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

  static const _brankas = MethodChannel('montirgo/brankas');

  final SharedPreferences _prefs;

  /// Tempat sesi teks biasa dari versi aplikasi sebelumnya.
  final String _kunciLama;
  String? _sesi;

  @override
  Future<void> initialize() async {
    final lama = _prefs.getString(_kunciLama);
    if (lama != null) {
      await persistSession(lama);
      await _prefs.remove(_kunciLama);
      return;
    }
    _sesi = await _panggil('baca');
  }

  @override
  Future<bool> hasAccessToken() async => _sesi != null;

  @override
  Future<String?> accessToken() async => _sesi;

  @override
  Future<void> persistSession(String persistSessionString) async {
    _sesi = persistSessionString;
    await _panggil('tulis', persistSessionString);
  }

  @override
  Future<void> removePersistedSession() async {
    _sesi = null;
    await _panggil('hapus');
  }

  Future<String?> _panggil(String metode, [String? isi]) async {
    try {
      return await _brankas.invokeMethod<String>(metode, isi);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
