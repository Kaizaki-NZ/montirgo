import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/providers/theme_provider.dart';
import 'package:montirgo/screens/shared/pratinjau_tema_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tanpa env.json aplikasi menampilkan petunjuk setup, bukan crash', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MontirGoApp(prefs: prefs));
    expect(find.text('Supabase belum diatur'), findsOneWidget);
  });

  Future<void> bukaPratinjau(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeProvider(prefs),
        child: Consumer<ThemeProvider>(
          builder: (context, tema, _) => MaterialApp(
            themeMode: tema.mode,
            darkTheme: ThemeData.dark(),
            home: const PratinjauTemaScreen(),
          ),
        ),
      ),
    );
  }

  testWidgets('pratinjau tema: tombol utama bisa ditekan', (tester) async {
    await bukaPratinjau(tester);
    final tombol = find.text('Cari Montir Terdekat');
    await tester.scrollUntilVisible(tombol, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(tombol);
    await tester.pump();
    expect(find.text('Mencari…'), findsOneWidget); // label saat memuat

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Tombol utama berfungsi.'), findsOneWidget);
  });

  testWidgets('ganti ke tema Gelap langsung berlaku', (tester) async {
    await bukaPratinjau(tester);
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
