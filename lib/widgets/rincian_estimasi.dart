import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/estimasi.dart';
import '../core/format.dart';
import '../core/theme.dart';
import 'app_card.dart';

/// Kartu estimasi Darurat (Stitch 4): total besar di atas, lalu rincian
/// harga paket + biaya jarak dengan angka tabular, dan catatan biaya akhir.
class RincianEstimasi extends StatelessWidget {
  const RincianEstimasi({
    super.key,
    required this.namaPaket,
    required this.estimasi,
    this.menghitung = false,
    this.jarakGagal = false,
  });

  final String namaPaket;
  final EstimasiDarurat estimasi;
  final bool menghitung;
  final bool jarakGagal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final ada = estimasi.jarakKm != null;

    final String labelJarak;
    final String nilaiJarak;
    if (menghitung) {
      labelJarak = 'Biaya jarak';
      nilaiJarak = 'Menghitung…';
    } else if (ada) {
      labelJarak =
          'Biaya jarak ±${formatJarak(estimasi.jarakKm!)} × ${formatRupiah(estimasi.tarifPerKm)}/km';
      nilaiJarak = formatRupiah(estimasi.biayaJarak);
    } else {
      labelJarak = 'Biaya jarak (${formatRupiah(estimasi.tarifPerKm)}/km)';
      nilaiJarak = 'Dihitung nanti';
    }

    final catatan = !menghitung && !ada
        ? jarakGagal
              ? 'Jarak ke montir belum bisa dihitung. Biaya jarak ditambahkan setelah montir ditemukan.'
              : 'Belum ada montir online di sekitarmu. Kamu tetap bisa mencoba mencari; '
                    'biaya jarak ditambahkan setelah montir ditemukan.'
        : 'Biaya akhir menyesuaikan pengecekan langsung dan suku cadang yang disetujui. '
              'Cara bayar dipilih setelah ini.';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimasi biaya',
            style: text.labelMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            formatRupiah(estimasi.total),
            style: text.headlineSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          _Baris(label: namaPaket, nilai: formatRupiah(estimasi.hargaPaket)),
          const SizedBox(height: AppSpace.xxs),
          _Baris(label: labelJarak, nilai: nilaiJarak),
          Divider(height: AppSpace.lg, color: p.border),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(AppIcons.info, size: 18, color: p.textSecondary),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(catatan, style: text.bodySmall)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris({required this.label, required this.nilai});

  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gaya = text.bodyMedium?.copyWith(color: p.textSecondary);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: gaya)),
        const SizedBox(width: AppSpace.sm),
        Text(
          nilai,
          textAlign: TextAlign.right,
          style: gaya?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
