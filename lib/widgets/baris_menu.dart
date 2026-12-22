import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';

/// Kelompok baris menu dalam satu kartu dengan judul kecil di atasnya
/// (layar 11, 12, dan 21).
class KelompokMenu extends StatelessWidget {
  const KelompokMenu({super.key, required this.judul, required this.isi});

  final String judul;
  final List<Widget> isi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpace.xxs,
              bottom: AppSpace.xs,
            ),
            child: Text(judul, style: text.labelMedium),
          ),
          Material(
            color: p.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              side: BorderSide(color: p.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < isi.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.border),
                  isi[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris menu: ikon, judul, keterangan, dan nilai di kanan.
/// Tanpa [onTap] baris hanya menampilkan informasi (tanpa tanda panah).
class BarisMenu extends StatelessWidget {
  const BarisMenu({
    super.key,
    required this.ikon,
    required this.judul,
    this.keterangan,
    this.nilai,
    this.warnaNilai,
    this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String? keterangan;
  final String? nilai;
  final Color? warnaNilai;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    // Tiap baris satu elemen sendiri untuk pembaca layar.
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.xs,
            ),
            child: Row(
              children: [
                Icon(ikon, size: 22, color: p.navy),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(judul, style: text.titleSmall),
                      if (keterangan != null)
                        Text(keterangan!, style: text.bodySmall),
                    ],
                  ),
                ),
                if (nilai != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  // Bukan Flexible: nilai cukup selebar teksnya supaya nilai dan
                  // panah tetap rata ke tepi kanan kartu.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      nilai!,
                      textAlign: TextAlign.end,
                      style: text.bodySmall?.copyWith(color: warnaNilai),
                    ),
                  ),
                ],
                if (onTap != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Icon(AppIcons.caretRight, size: 18, color: p.textSecondary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
