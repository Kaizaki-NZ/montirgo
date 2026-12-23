import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';

/// Logo MontirGo: kepala kunci pas yang sekaligus pin lokasi, dengan baut
/// sebagai titiknya. Bentuknya sama dengan
/// design-system/montirgo/logo/montirgo-simbol.svg.
class LogoMontirGo extends StatelessWidget {
  const LogoMontirGo({super.key, this.tinggi = 32});

  final double tinggi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return CustomPaint(
      size: Size(tinggi * _PelukisLogo.rasio, tinggi),
      painter: _PelukisLogo(pin: p.navy, baut: p.brand),
    );
  }
}

/// Logo dengan tulisan "MontirGo" di sampingnya.
class MerekMontirGo extends StatelessWidget {
  const MerekMontirGo({super.key, this.tinggi = 32, this.gaya});

  final double tinggi;

  /// Bawaan: titleLarge.
  final TextStyle? gaya;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dasar = gaya ?? Theme.of(context).textTheme.titleLarge;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LogoMontirGo(tinggi: tinggi),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: 'Montir',
              children: [
                TextSpan(
                  text: 'Go',
                  style: TextStyle(color: p.brand),
                ),
              ],
            ),
            style: dasar?.copyWith(color: p.navy, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PelukisLogo extends CustomPainter {
  const _PelukisLogo({required this.pin, required this.baut});

  final Color pin;
  final Color baut;

  // Kotak isi logo di kanvas SVG 256 × 256.
  static const _kotak = Rect.fromLTRB(40, 28.5, 216, 232);
  static final rasio = _kotak.width / _kotak.height;

  static final _pin = _bentuk(const [
    (172, 40.62, 0),
    (192.84, 32.51, 12),
    (198.22, 145.04, 88),
    (135.18, 228.49, 0),
    (120.82, 228.49, 9),
    (57.78, 145.04, 0),
    (63.16, 32.51, 88),
    (84, 40.62, 12),
    (84, 104, 0),
    (128, 129.4, 0),
    (172, 104, 0),
  ]);
  static final _baut = _bentuk(const [
    (126.5, 45.47, 0),
    (129.5, 45.47, 3),
    (155.94, 60.73, 0),
    (157.44, 63.33, 3),
    (157.44, 93.87, 0),
    (155.94, 96.47, 3),
    (129.5, 111.73, 0),
    (126.5, 111.73, 3),
    (100.06, 96.47, 0),
    (98.56, 93.87, 3),
    (98.56, 63.33, 0),
    (100.06, 60.73, 3),
  ]);

  /// Titik (x, y, radius): radius 0 = garis lurus, selain itu busur.
  static Path _bentuk(List<(double, double, double)> titik) {
    final jalur = Path()..moveTo(titik.first.$1, titik.first.$2);
    for (final (x, y, r) in titik.skip(1)) {
      if (r == 0) {
        jalur.lineTo(x, y);
      } else {
        jalur.arcToPoint(Offset(x, y), radius: Radius.circular(r));
      }
    }
    return jalur..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.height / _kotak.height)
      ..translate(-_kotak.left, -_kotak.top)
      ..drawPath(_pin, Paint()..color = pin)
      ..drawPath(_baut, Paint()..color = baut);
  }

  @override
  bool shouldRepaint(_PelukisLogo lama) => lama.pin != pin || lama.baut != baut;
}
