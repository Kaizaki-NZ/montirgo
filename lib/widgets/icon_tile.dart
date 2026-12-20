import 'package:flutter/material.dart';

import '../core/colors.dart';

/// Lingkaran berlatar tint dengan ikon di tengah. Dipakai sebagai ilustrasi
/// sederhana (onboarding, izin lokasi, state kosong) tanpa file gambar.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.size = 112, this.tone = IconTileTone.brand});

  final IconData icon;
  final double size;
  final IconTileTone tone;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (Color latar, Color ikon) = switch (tone) {
      IconTileTone.brand => (p.brandTint, p.brand),
      IconTileTone.navy => (p.navyTint, p.navy),
      IconTileTone.danger => (p.dangerTint, p.danger),
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: latar, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.46, color: ikon),
    );
  }
}

enum IconTileTone { brand, navy, danger }
