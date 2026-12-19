import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';

/// Kartu dasar: putih, sudut 16, tepi 1 px, padding 16.
/// [isActive] = kartu aktif (Pesanan Aktif, order masuk, pilihan terpilih):
/// latar tint oranye + tepi penuh oranye. Tidak pernah garis di satu sisi.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.isActive = false, this.onTap});

  final Widget child;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppRadius.lg);

    return Material(
      color: isActive ? p.brandTint : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: isActive ? p.brandBorder : p.border),
      ),
      // Bayangan "card" hanya di mode terang (DESIGN.md: Elevation & Depth).
      shadowColor: isDark ? Colors.transparent : const Color(0x0F0F172A),
      elevation: isDark ? 0 : 2,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: child),
      ),
    );
  }
}
