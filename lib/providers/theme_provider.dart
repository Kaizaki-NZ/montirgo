import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan pilihan tema: Terang / Gelap / Ikuti Sistem (default).
/// Disimpan di SharedPreferences supaya tetap sama saat aplikasi dibuka lagi.
class ThemeProvider extends ChangeNotifier {
  ThemeProvider(this._prefs) : _mode = _baca(_prefs);

  static const String _kunci = 'tema_aplikasi';

  final SharedPreferences _prefs;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  Future<void> setMode(ThemeMode modeBaru) async {
    if (modeBaru == _mode) return;
    _mode = modeBaru;
    notifyListeners(); // tema langsung berganti tanpa restart
    await _prefs.setString(_kunci, modeBaru.name);
  }

  static ThemeMode _baca(SharedPreferences prefs) {
    final tersimpan = prefs.getString(_kunci);
    return ThemeMode.values.firstWhere(
      (m) => m.name == tersimpan,
      orElse: () => ThemeMode.system,
    );
  }
}
