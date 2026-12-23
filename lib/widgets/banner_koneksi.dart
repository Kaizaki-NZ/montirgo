import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../providers/koneksi_provider.dart';

/// Banner atas "Tidak ada koneksi internet" di semua layar (MASTER.md bagian
/// 5). [child] tetap tampil dengan data terakhirnya.
class BannerKoneksi extends StatelessWidget {
  const BannerKoneksi({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final koneksi = context.watch<KoneksiProvider>();
    final putus = !koneksi.tersambung;
    // Susunannya selalu sama supaya layar di bawahnya tidak dibangun ulang
    // dari awal saat banner muncul atau hilang.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (putus) _Isi(onCobaLagi: koneksi.periksa) else const SizedBox(),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: putus,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Isi extends StatelessWidget {
  const _Isi({required this.onCobaLagi});

  final VoidCallback onCobaLagi;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppPalette.light.navy,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpace.pageMargin),
            child: Row(
              children: [
                const Icon(AppIcons.wifiSlash, size: 20, color: Colors.white),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Tidak ada koneksi internet',
                      style: text.labelLarge?.copyWith(color: Colors.white),
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: onCobaLagi,
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
