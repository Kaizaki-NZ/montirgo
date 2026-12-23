import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:montirgo/core/colors.dart';
import 'package:montirgo/core/theme.dart';
import 'package:montirgo/widgets/logo_montirgo.dart';

import 'auth_gate_test.dart' show jalankan;

void main() {
  testWidgets('layar Masuk memakai logo, juga di HP kecil huruf 200%', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await jalankan(tester);
    expect(find.byType(LogoMontirGo), findsOneWidget);
    expect(find.text('MontirGo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (nama, tema) in [('terang', lightTheme), ('gelap', darkTheme)]) {
    testWidgets('logo tergambar utuh di tema $nama', (tester) async {
      final kunci = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: tema,
          home: Center(
            child: RepaintBoundary(
              key: kunci,
              child: const LogoMontirGo(tinggi: 203.5),
            ),
          ),
        ),
      );
      final p = AppPalette.of(kunci.currentContext!);
      final batas =
          kunci.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late ByteData piksel;
      late int lebar;
      await tester.runAsync(() async {
        final gambar = await batas.toImage();
        lebar = gambar.width;
        piksel = (await gambar.toByteData())!;
      });
      // Titik memakai koordinat SVG 256 × 256 (isi mulai di 40; 28,5).
      Color warna(double x, double y) {
        final i = ((y - 28.5).floor() * lebar + (x - 40).floor()) * 4;
        return Color.fromARGB(
          piksel.getUint8(i + 3),
          piksel.getUint8(i),
          piksel.getUint8(i + 1),
          piksel.getUint8(i + 2),
        );
      }

      expect(warna(128, 78), p.brand); // baut
      expect(warna(128, 180), p.navy); // badan pin
      expect(warna(60, 78), p.navy); // rahang kiri
      expect(warna(196, 78), p.navy); // rahang kanan
      expect(warna(90, 78).a, 0); // celah rahang
      expect(warna(50, 220).a, 0); // luar pin
    });
  }

  test('ikon Android memakai bentuk yang sama dengan SVG induk', () {
    final bentuk = RegExp(r' d="([^"]+)"')
        .allMatches(
          File('design-system/montirgo/logo/montirgo-simbol.svg')
              .readAsStringSync(),
        )
        .map((m) => m[1]!);
    expect(bentuk, hasLength(2));
    for (final berkas in [
      'ic_launcher_depan',
      'ic_launcher_mono',
      'logo_pembuka',
    ]) {
      final xml = File('android/app/src/main/res/drawable/$berkas.xml')
          .readAsStringSync();
      expect(bentuk.every(xml.contains), isTrue, reason: berkas);
    }
  });
}
