import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../models/vehicle.dart';

/// Saklar Motor/Mobil: wadah abu-abu, pilihan aktif berupa tombol putih.
/// Dipakai form Darurat dan Tambah Kendaraan.
class PilihJenisKendaraan extends StatelessWidget {
  const PilihJenisKendaraan({
    super.key,
    required this.dipilih,
    required this.onPilih,
  });

  final VehicleType dipilih;
  final ValueChanged<VehicleType> onPilih;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (final jenis in VehicleType.values) ...[
            if (jenis != VehicleType.values.first)
              const SizedBox(width: AppSpace.xxs),
            Expanded(
              child: Builder(
                builder: (context) {
                  final aktif = dipilih == jenis;
                  return Semantics(
                    selected: aktif,
                    button: true,
                    child: Material(
                      color: aktif ? p.surface : Colors.transparent,
                      elevation: aktif ? 1 : 0,
                      shadowColor: const Color(0x220F172A),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        onTap: () => onPilih(jenis),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: SizedBox(
                          height: AppSpace.touchTarget,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                jenis == VehicleType.motor
                                    ? AppIcons.motorcycle
                                    : AppIcons.car,
                                size: 20,
                                color: aktif ? p.brand : p.textSecondary,
                              ),
                              const SizedBox(width: AppSpace.xs),
                              Text(
                                jenis.label,
                                style: text.titleSmall?.copyWith(
                                  color: aktif ? p.navy : p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
