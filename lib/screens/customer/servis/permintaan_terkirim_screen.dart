import 'package:flutter/material.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/mitra_terdekat.dart';
import '../../../models/order.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/primary_button.dart';
import 'pesanan_servis_screen.dart';

/// Permintaan Servis Berkala berhasil dikirim. Tombol utama "Lihat Pesanan".
class PermintaanTerkirimScreen extends StatelessWidget {
  const PermintaanTerkirimScreen({
    super.key,
    required this.order,
    required this.mitra,
  });

  final Order order;
  final MitraTerdekat mitra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final jadwal = order.scheduledAt;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const IconTile(icon: AppIcons.paperPlaneTilt),
                        const SizedBox(height: AppSpace.lg),
                        Text(
                          'Permintaan terkirim',
                          textAlign: TextAlign.center,
                          style: text.headlineSmall,
                        ),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          '${mitra.nama} punya waktu 2 jam untuk menjawab. '
                          'Jawabannya muncul di Beranda dan tab Pesanan.',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpace.md),
                        Text(
                          [
                            order.judul,
                            if (jadwal != null) formatJadwal(jadwal),
                          ].join('\n'),
                          textAlign: TextAlign.center,
                          style: text.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              PrimaryButton(
                label: 'Lihat Pesanan',
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => PesananServisScreen(order: order),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
