import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mengingat apakah pengguna sudah melihat 3 slide onboarding,
/// supaya onboarding hanya tampil saat aplikasi pertama kali dibuka.
class OnboardingProvider extends ChangeNotifier {
  OnboardingProvider(this._prefs) : _sudahDilihat = _prefs.getBool(_kunci) ?? false;

  static const String _kunci = 'onboarding_sudah_dilihat';

  final SharedPreferences _prefs;
  bool _sudahDilihat;

  bool get sudahDilihat => _sudahDilihat;

  Future<void> tandaiSelesai() async {
    _sudahDilihat = true;
    notifyListeners();
    await _prefs.setBool(_kunci, true);
  }
}
