import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';

/// Kotak pesan error di dalam form (merah hanya untuk error, MASTER.md).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.pesan});

  final String pesan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      liveRegion: true, // dibacakan pembaca layar saat muncul
      child: Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: p.dangerTint,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.warningCircle, size: 20, color: p.danger),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                pesan,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: p.dangerText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
