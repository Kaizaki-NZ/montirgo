import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/format.dart';
import '../core/teks_bayar.dart';
import '../core/theme.dart';
import '../providers/lacak_provider.dart';

/// Montir mengajukan harga yang jauh di atas estimasi: pelanggan melihat
/// keduanya beserta alasannya, lalu setuju atau menolak. Tanpa persetujuan,
/// database menolak harga itu saat order diselesaikan.
class KartuAjuanHarga extends StatelessWidget {
  const KartuAjuanHarga({super.key, required this.lacak});

  final LacakProvider lacak;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = lacak.order;
    final ajuan = o.ajuanHarga!;
    final jawab = lacak.memproses
        ? null
        : (bool setuju) => lacak.jawabHarga(setuju: setuju);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.brandTint,
        border: Border.all(color: p.brandBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Setujui harga baru?', style: text.titleMedium),
          const SizedBox(height: AppSpace.xs),
          _Baris('Estimasi awal', formatRupiah(o.estimatedPrice ?? 0)),
          _Baris('Harga yang diajukan', formatRupiah(ajuan.harga), tebal: true),
          const SizedBox(height: AppSpace.xs),
          Text('Alasan: ${ajuan.alasan}', style: text.bodyMedium),
          const SizedBox(height: AppSpace.xs),
          Text(
            'Kalau menolak, ${o.sebutanMitra.toLowerCase()} hanya bisa menagih '
            'paling tinggi ${formatRupiah(o.batasHarga)}. '
            '${o.kalimatBayarBerjalan}',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: jawab == null ? null : () => jawab(true),
            icon: const Icon(AppIcons.checkCircle),
            label: Text('Setuju ${formatRupiah(ajuan.harga)}'),
          ),
          const SizedBox(height: AppSpace.xs),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: jawab == null ? null : () => jawab(false),
            child: const Text('Tolak Harga Baru'),
          ),
        ],
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai, {this.tebal = false});

  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Wrap: angka turun ke baris baru saat teks HP besar.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpace.sm,
        children: [
          Text(label, style: text.bodyMedium),
          Text(
            nilai,
            style: (tebal ? text.titleMedium : text.titleSmall)?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
