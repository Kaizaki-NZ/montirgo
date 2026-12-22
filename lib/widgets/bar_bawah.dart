import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';

/// Bar tombol utama yang menempel di bawah layar, dengan garis tipis di atas.
class BarBawah extends StatelessWidget {
  const BarBawah({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.pageMargin,
            vertical: AppSpace.sm,
          ),
          child: child,
        ),
      ),
    );
  }
}
