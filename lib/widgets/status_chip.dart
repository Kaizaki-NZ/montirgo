import 'package:flutter/material.dart';

import '../core/colors.dart';

/// Jenis warna chip status. Status selalu teks + warna (+ ikon bila ada),
/// tidak pernah warna saja.
enum ChipTone { brand, success, danger, navy }

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, this.tone = ChipTone.brand, this.icon});

  final String label;
  final ChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (Color latar, Color teks) = switch (tone) {
      ChipTone.brand => (p.brandTint, p.primary),
      ChipTone.success => (p.successTint, p.success),
      ChipTone.danger => (p.dangerTint, p.dangerText),
      ChipTone.navy => (p.navyTint, p.navy),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: teks), const SizedBox(width: 4)],
          // Flexible: label panjang dipotong, bukan meluap, saat teks HP besar.
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: teks),
            ),
          ),
        ],
      ),
    );
  }
}
