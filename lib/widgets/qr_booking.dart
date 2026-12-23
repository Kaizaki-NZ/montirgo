import 'package:flutter/material.dart';

import '../core/qr_kecil.dart';
import '../core/theme.dart';

/// QR kode booking di atas latar putih (juga di mode gelap, supaya terbaca
/// pemindai).
class QrBooking extends StatelessWidget {
  const QrBooking(this.kode, {super.key, this.ukuran = 112});

  final String kode;
  final double ukuran;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Kode QR booking $kode',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: CustomPaint(
          size: Size.square(ukuran),
          painter: _PelukisQr(buatQrKecil(kode)),
        ),
      ),
    );
  }
}

class _PelukisQr extends CustomPainter {
  _PelukisQr(this.kotak);

  /// Tepi putih wajib di sekeliling QR (4 kotak menurut standar).
  static const _tepi = 4;

  final List<List<bool>> kotak;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final sisi = size.width / (kotak.length + _tepi * 2);
    final gelap = Path();
    for (var b = 0; b < kotak.length; b++) {
      for (var k = 0; k < kotak.length; k++) {
        if (!kotak[b][k]) continue;
        gelap.addRect(
          Rect.fromLTWH((k + _tepi) * sisi, (b + _tepi) * sisi, sisi, sisi),
        );
      }
    }
    canvas.drawPath(
      gelap,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_PelukisQr lama) => lama.kotak != kotak;
}
