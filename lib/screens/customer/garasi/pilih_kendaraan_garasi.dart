import 'package:flutter/material.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';
import '../../../widgets/app_card.dart';
import 'tambah_kendaraan_screen.dart';

/// Kendaraan di Garasi yang sejenis, bila ada: pilih salah satu atau
/// "Kendaraan lain". Garasi kosong → hanya ajakan menambah kendaraan.
class PilihKendaraanGarasi extends StatelessWidget {
  const PilihKendaraanGarasi({
    super.key,
    required this.garasi,
    required this.jenis,
    required this.dipilih,
    required this.onPilih,
    required this.onDitambah,
  });

  final List<Vehicle> garasi;
  final VehicleType jenis;

  /// Null = "Kendaraan lain".
  final Vehicle? dipilih;
  final ValueChanged<Vehicle?> onPilih;

  /// Setelah kendaraan baru disimpan: muat ulang Garasi.
  final Future<void> Function() onDitambah;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    final sejenis = garasi.where((k) => k.type == jenis).toList();

    if (garasi.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Belum ada kendaraan di Garasi. Pilih jenisnya saja dulu.',
                style: text.bodySmall,
              ),
            ),
            TextButton(
              onPressed: () async {
                final baru = await Navigator.of(context).push<Vehicle>(
                  MaterialPageRoute(
                    builder: (_) => TambahKendaraanScreen(jenisAwal: jenis),
                  ),
                );
                if (baru != null) await onDitambah();
              },
              child: const Text('Tambah Kendaraan'),
            ),
          ],
        ),
      );
    }
    if (sejenis.isEmpty) return const SizedBox.shrink();

    Widget baris({
      required bool dipilih,
      required VoidCallback onTap,
      required Widget isi,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Semantics(
          selected: dipilih,
          child: AppCard(
            isActive: dipilih,
            onTap: onTap,
            child: Row(
              children: [
                Expanded(child: isi),
                Icon(
                  dipilih ? AppIconsFill.checkCircle : AppIcons.circle,
                  color: dipilih ? p.brand : p.border,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in sejenis)
          baris(
            dipilih: dipilih?.id == k.id,
            onTap: () => onPilih(k),
            isi: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k.nama, style: text.titleSmall),
                Text(
                  k.plateNumber,
                  style: text.bodySmall?.copyWith(fontFamily: kFontMono),
                ),
              ],
            ),
          ),
        baris(
          dipilih: dipilih == null,
          onTap: () => onPilih(null),
          isi: Text('Kendaraan lain', style: text.titleSmall),
        ),
      ],
    );
  }
}
