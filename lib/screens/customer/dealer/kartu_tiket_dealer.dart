import 'package:flutter/material.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../widgets/status_chip.dart';

/// Tag "Dealer Resmi" di daftar pesanan dan Beranda.
class ChipDealer extends StatelessWidget {
  const ChipDealer({super.key});

  @override
  Widget build(BuildContext context) => const StatusChip(
    label: 'Dealer Resmi',
    tone: ChipTone.navy,
    icon: AppIcons.storefront,
  );
}

String _jadwal(BookingDealer b) => '${formatJadwal(keWib(b.jadwal))} WIB';

/// Booking dealer terdekat di Beranda, sejajar dengan kartu Pesanan Aktif.
class KartuTiketBeranda extends StatelessWidget {
  const KartuTiketBeranda({
    super.key,
    required this.booking,
    required this.onLihat,
  });

  final BookingDealer booking;
  final VoidCallback onLihat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: 'Tiket dealer',
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: p.brandTint,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: p.brandBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const ChipDealer(),
                      Text(booking.status.label, style: text.titleSmall),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    '${booking.dealer.nama}\n${_jadwal(booking)}',
                    style: text.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            FilledButton(
              onPressed: onLihat,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, AppSpace.touchTarget),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                textStyle: text.labelMedium,
              ),
              child: const Text('Lihat Tiket'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Booking dealer di tab Pesanan (Berlangsung dan Riwayat).
class KartuTiketPesanan extends StatelessWidget {
  const KartuTiketPesanan({
    super.key,
    required this.booking,
    required this.onLihat,
  });

  final BookingDealer booking;
  final VoidCallback onLihat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final b = booking;
    final berjalan = b.status.berjalan;
    const ukuranTombol = Size.fromHeight(AppSpace.touchTarget);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: berjalan ? p.brand : p.border,
          width: berjalan ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xxs,
            children: [
              const ChipDealer(),
              StatusChip(
                label: b.status.label,
                tone: switch (b.status) {
                  StatusDealer.selesai => ChipTone.success,
                  StatusDealer.dibatalkan => ChipTone.danger,
                  _ => ChipTone.brand,
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            ['Servis Berkala', ?b.namaKendaraan].join(' • '),
            style: text.titleMedium,
          ),
          Text(
            '${b.dealer.nama}\n${_jadwal(b)}',
            style: text.bodySmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          if (berjalan)
            FilledButton(
              onPressed: onLihat,
              style: FilledButton.styleFrom(minimumSize: ukuranTombol),
              child: const Text('Lihat Tiket'),
            )
          else
            OutlinedButton(
              onPressed: onLihat,
              style: OutlinedButton.styleFrom(minimumSize: ukuranTombol),
              child: const Text('Lihat Tiket'),
            ),
        ],
      ),
    );
  }
}
