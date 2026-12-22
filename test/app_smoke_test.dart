import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:montirgo/providers/theme_provider.dart';
import 'package:montirgo/screens/shared/pengaturan_screen.dart';
import 'package:montirgo/services/location_service.dart';
import 'package:montirgo/widgets/primary_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  testWidgets('tanpa env.json aplikasi menampilkan petunjuk setup, bukan crash', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MontirGoApp(prefs: prefs));
    expect(find.text('Supabase belum diatur'), findsOneWidget);
  });

  testWidgets('tombol utama: bisa ditekan, label berganti & nonaktif saat memuat', (tester) async {
    var ditekan = 0;
    Widget tombol({required bool memuat}) => MaterialApp(
      home: PrimaryButton(
        label: 'Cari Montir Terdekat',
        loadingLabel: 'Mencari…',
        isLoading: memuat,
        onPressed: () => ditekan++,
      ),
    );
    await tester.pumpWidget(tombol(memuat: false));
    await tester.tap(find.text('Cari Montir Terdekat'));
    expect(ditekan, 1);

    await tester.pumpWidget(tombol(memuat: true));
    await tester.tap(find.text('Mencari…'));
    expect(ditekan, 1);
  });

  Future<SharedPreferences> bukaPengaturan(WidgetTester tester, IzinLokasi izin) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          Provider<LocationService>(create: (_) => FakeLocationService(izin)),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, tema, _) => MaterialApp(
            themeMode: tema.mode,
            darkTheme: ThemeData.dark(),
            home: const PengaturanScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('Pengaturan: tema Gelap langsung berlaku dan tersimpan', (tester) async {
    final prefs = await bukaPengaturan(tester, IzinLokasi.diizinkan);
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(ThemeProvider(prefs).mode, ThemeMode.dark);
  });

  testWidgets('Pengaturan: status izin lokasi', (tester) async {
    await bukaPengaturan(tester, IzinLokasi.diizinkan);
    expect(find.text('Diizinkan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await bukaPengaturan(tester, IzinLokasi.gpsMati);
    expect(find.text('GPS mati'), findsOneWidget);
  });
}
