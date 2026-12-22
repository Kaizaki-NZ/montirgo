import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';
import '../../../providers/servis_provider.dart';
import '../../../widgets/app_card.dart';
import '../garasi/tambah_kendaraan_screen.dart';

/// Kendaraan yang akan diservis, dengan tombol Ganti. Garasi kosong → ajakan
/// Tambah Kendaraan di tempat (layar 39), tanpa kehilangan isian lain.
class KartuKendaraanServis extends StatelessWidget {
  const KartuKendaraanServis({super.key});

  Future<void> _tambah(BuildContext context) async {
    final servis = context.read<ServisProvider>();
    final baru = await Navigator.of(context).push<Vehicle>(
      MaterialPageRoute(builder: (_) => const TambahKendaraanScreen()),
    );
    if (baru != null) await servis.kendaraanDitambah(baru);
  }

  Future<void> _ganti(BuildContext context) async {
    final servis = context.read<ServisProvider>();
    // Nilai: Vehicle = dipilih, true = Tambah Kendaraan, null = ditutup.
    final pilihan = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _SheetKendaraan(garasi: servis.garasi, dipilih: servis.kendaraan?.id),
    );
    if (pilihan is Vehicle) return servis.pilihKendaraan(pilihan);
    if (pilihan == true && context.mounted) await _tambah(context);
  }

  @override
  Widget build(BuildContext context) {
    final servis = context.watch<ServisProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final k = servis.kendaraan;

    if (k == null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Belum ada kendaraan', style: text.titleSmall),
            const SizedBox(height: AppSpace.xxs),
            Text(
              'Tambahkan kendaraan yang mau diservis supaya mitra tahu apa '
              'yang harus disiapkan.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.sm),
            OutlinedButton.icon(
              onPressed: () => _tambah(context),
              icon: const Icon(AppIcons.plus),
              label: const Text('Tambah Kendaraan'),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.brandTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              k.type == VehicleType.mobil ? AppIcons.car : AppIcons.motorcycle,
              size: 24,
              color: p.primary,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: _NamaKendaraan(k)),
          TextButton(
            onPressed: () => _ganti(context),
            child: const Text('Ganti'),
          ),
        ],
      ),
    );
  }
}

class _NamaKendaraan extends StatelessWidget {
  const _NamaKendaraan(this.kendaraan);

  final Vehicle kendaraan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(kendaraan.nama, style: text.titleSmall),
        Text(
          kendaraan.plateNumber,
          style: text.bodySmall?.copyWith(fontFamily: kFontMono),
        ),
      ],
    );
  }
}

class _SheetKendaraan extends StatelessWidget {
  const _SheetKendaraan({required this.garasi, required this.dipilih});

  final List<Vehicle> garasi;
  final String? dipilih;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpace.pageMargin,
            0,
            AppSpace.pageMargin,
            AppSpace.md,
          ),
          children: [
            Text('Pilih kendaraan', style: text.titleLarge),
            const SizedBox(height: AppSpace.sm),
            for (final v in garasi) ...[
              Semantics(
                selected: v.id == dipilih,
                child: AppCard(
                  isActive: v.id == dipilih,
                  onTap: () => Navigator.pop(context, v),
                  child: Row(
                    children: [
                      Expanded(child: _NamaKendaraan(v)),
                      Icon(
                        v.id == dipilih
                            ? AppIconsFill.checkCircle
                            : AppIcons.circle,
                        color: v.id == dipilih ? p.brand : p.border,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
            ],
            TextButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(AppIcons.plus),
              label: const Text('Tambah Kendaraan'),
            ),
          ],
        ),
      ),
    );
  }
}
