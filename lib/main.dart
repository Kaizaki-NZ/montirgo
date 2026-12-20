import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'providers/onboarding_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/shared/auth_gate.dart';
import 'screens/shared/setup_supabase_screen.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/profile_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Supabase hanya diinisialisasi bila kuncinya diisi lewat env.json.
  // Tanpa kunci, aplikasi menampilkan petunjuk setup (bukan crash).
  ProfileService? profil;
  AuthProvider? auth;
  if (Env.isSupabaseConfigured) {
    // Kunci "anon" lama maupun "publishable" baru dari dashboard sama-sama bisa dipakai.
    await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
    final client = Supabase.instance.client;
    profil = ProfileService(client);
    auth = AuthProvider(AuthService(client), profil);
  }

  // Notifikasi lokal diinisialisasi di sini mulai M4.

  runApp(MontirGoApp(prefs: prefs, auth: auth, profil: profil));
}

class MontirGoApp extends StatelessWidget {
  const MontirGoApp({super.key, required this.prefs, this.auth, this.profil, this.lokasi});

  final SharedPreferences prefs;

  /// Null bila Supabase belum diatur. Di tes diisi versi palsu (fake).
  final AuthProvider? auth;
  final ProfileService? profil;

  /// Null = LocationService sungguhan (GPS). Di tes diisi versi palsu.
  final LocationService? lokasi;

  @override
  Widget build(BuildContext context) {
    final auth = this.auth;
    final profil = this.profil;
    final supabaseSiap = auth != null && profil != null;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
        ChangeNotifierProvider(create: (_) => OnboardingProvider(prefs)),
        Provider<LocationService>(create: (_) => lokasi ?? LocationService()),
        if (supabaseSiap) ...[
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider<ProfileService>.value(value: profil),
        ],
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, tema, _) => MaterialApp(
          title: 'MontirGo',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: tema.mode,
          home: supabaseSiap ? const AuthGate() : const SetupSupabaseScreen(),
        ),
      ),
    );
  }
}
