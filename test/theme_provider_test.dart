import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/providers/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('default Ikuti Sistem', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = ThemeProvider(await SharedPreferences.getInstance());
    expect(provider.mode, ThemeMode.system);
  });

  test('pilihan tema tersimpan dan terbaca lagi', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await ThemeProvider(prefs).setMode(ThemeMode.dark);
    expect(ThemeProvider(prefs).mode, ThemeMode.dark);
  });
}
