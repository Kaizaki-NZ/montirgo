import 'package:flutter/material.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/vehicle.dart';

/// Baris pengingat terdekat di bawah kartu kendaraan (Beranda dan Garasi):
/// "Ganti oli di 14.450 km". Ketuk → Pengingat Servis (17).
class BarisPengingat extends StatelessWidget {
  const BarisPengingat({
    super.key,
    required this.kendaraan,
    required this.onTap,
  });

  final Vehicle kendaraan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final c = kendaraan.pengingatTerdekat;
    final waktunya = c?.sudahWaktunya(kendaraan.odometerTerakhir) ?? false;

    return Material(
      color: p.surface,
      child: Semantics(
        // Tombol sendiri untuk pembaca layar, terpisah dari kartunya.
        container: true,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpace.touchTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    waktunya ? AppIcons.warningCircle : AppIcons.wrench,
                    size: 18,
                    color: waktunya ? p.danger : p.brand,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text(
                      c == null
                          ? 'Isi km servis terakhir untuk melihat pengingat'
                          : waktunya
                          ? 'Waktunya ${c.namaPaket.toLowerCase()} '
                                '(sejak ${formatKm(c.targetKm)})'
                          : '${c.namaPaket} di ${formatKm(c.targetKm)}',
                      style: text.bodySmall?.copyWith(
                        color: waktunya ? p.danger : p.navy,
                        fontWeight: c == null ? null : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Icon(AppIcons.caretRight, size: 18, color: p.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
