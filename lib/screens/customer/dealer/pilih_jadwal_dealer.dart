import 'package:flutter/material.dart';

import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../providers/dealer_provider.dart';
import '../../../widgets/chip_pilihan.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/field_label.dart';

/// Pilihan hari dan jam di satu dealer (layar 43 dan Ubah Jadwal). Jam yang
/// penuh tetap tampil, tetapi tidak bisa ditekan.
class PilihJadwalDealer extends StatelessWidget {
  const PilihJadwalDealer({
    super.key,
    required this.jadwal,
    this.pertama = false,
    this.jadwalLama,
  });

  final JadwalDealerProvider jadwal;
  final bool pertama;

  /// Jadwal booking yang sedang diubah: ditandai "Jadwalmu", bukan "Penuh".
  final DateTime? jadwalLama;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final abu = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: p.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel('Hari', pertama: pertama),
        Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            for (final t in jadwal.daftarTanggal)
              ChipPilihan(
                label: '${formatHari(t)} ${t.day}',
                dipilih: t == jadwal.tanggal,
                onTap: () => jadwal.pilihTanggal(t),
              ),
          ],
        ),
        const FieldLabel('Jam (WIB)'),
        if (jadwal.tanggal == null)
          Text('Pilih hari dulu.', style: abu)
        else if (jadwal.galatSlot != null) ...[
          ErrorBanner(pesan: jadwal.galatSlot!),
          const SizedBox(height: AppSpace.xs),
          OutlinedButton(
            onPressed: jadwal.muatSlot,
            child: const Text('Coba Lagi'),
          ),
        ] else if (jadwal.slot.isEmpty)
          jadwal.memuatSlot
              ? const LinearProgressIndicator()
              : Text('Tidak ada jam tersisa. Pilih hari lain.', style: abu)
        else
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              for (final s in jadwal.slot)
                if (jadwalLama != null && s.mulai.isAtSameMomentAs(jadwalLama!))
                  _TidakBisa('${formatJam(keWib(s.mulai))} • Jadwalmu')
                else if (s.penuh)
                  _TidakBisa('${formatJam(keWib(s.mulai))} • Penuh')
                else
                  ChipPilihan(
                    label: formatJam(keWib(s.mulai)),
                    dipilih: s.mulai == jadwal.jadwal,
                    onTap: () => jadwal.pilihSlot(s),
                  ),
            ],
          ),
      ],
    );
  }
}

/// Jam yang tampil tetapi tidak bisa ditekan.
class _TidakBisa extends StatelessWidget {
  const _TidakBisa(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      enabled: false,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpace.touchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        decoration: ShapeDecoration(
          color: p.surfaceSubtle,
          shape: StadiumBorder(side: BorderSide(color: p.border)),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            teks,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: p.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
