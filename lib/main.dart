import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme.dart';
import 'providers/theme_provider.dart';
import 'screens/shared/pratinjau_tema_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Supabase & notifikasi diinisialisasi di sini mulai M1–M4.

  runApp(MontirGoApp(prefs: prefs));
}

class MontirGoApp extends StatelessWidget {
  const MontirGoApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, tema, _) => MaterialApp(
          title: 'MontirGo',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: tema.mode,
          // Sementara M0. Mulai M2 diganti AuthGate (role routing).
          home: const PratinjauTemaScreen(),
        ),
      ),
    );
  }
}
