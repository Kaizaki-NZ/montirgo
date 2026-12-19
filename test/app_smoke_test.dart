import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('aplikasi terbuka, tombol utama bisa ditekan', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MontirGoApp(prefs: prefs));

    expect(find.text('MontirGo · Pratinjau Tema'), findsOneWidget);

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
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MontirGoApp(prefs: prefs));

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
