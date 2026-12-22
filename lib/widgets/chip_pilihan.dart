import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';

/// Chip pilihan (DESIGN.md: filter chip), tunggal atau ganda. Dipilih = tint oranye +
/// garis oranye; belum dipilih = putih + garis abu-abu. Tinggi minimal 48dp.
class ChipPilihan extends StatelessWidget {
  const ChipPilihan({
    super.key,
    required this.label,
    required this.dipilih,
    required this.onTap,
  });

  final String label;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bentuk = StadiumBorder(
      side: BorderSide(color: dipilih ? p.brand : p.border),
    );
    return Semantics(
      selected: dipilih,
      button: true,
      child: Material(
        color: dipilih ? p.brandTint : p.surface,
        shape: bentuk,
        child: InkWell(
          onTap: onTap,
          customBorder: bentuk,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpace.touchTarget,
              minWidth: 76,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: dipilih ? p.primary : p.navy,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
