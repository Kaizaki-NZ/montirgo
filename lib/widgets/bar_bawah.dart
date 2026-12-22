import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';
import 'error_banner.dart';

/// Bar tombol utama yang menempel di bawah layar, dengan garis tipis di atas.
/// [galat] tampil tepat di atas tombol, supaya terlihat walau isi layar
/// panjang dan sedang digulir.
class BarBawah extends StatelessWidget {
  const BarBawah({super.key, required this.child, this.galat});

  final Widget child;
  final String? galat;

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
          child: galat == null
              ? child
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ErrorBanner(pesan: galat!),
                    const SizedBox(height: AppSpace.sm),
                    child,
                  ],
                ),
        ),
      ),
    );
  }
}
