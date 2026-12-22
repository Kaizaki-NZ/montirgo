import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import 'app_card.dart';

/// Penunjuk 4 langkah pendaftaran mitra (layar 29–33): Akun, Dokumen,
/// Keahlian, Kuis. [aktif] = langkah sekarang (1–4), 5 = semua selesai.
class LangkahPendaftaran extends StatelessWidget {
  const LangkahPendaftaran({super.key, required this.aktif});

  final int aktif;

  static const _nama = ['Akun', 'Dokumen', 'Keahlian', 'Kuis'];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: aktif > 4
          ? 'Semua langkah pendaftaran selesai'
          : 'Langkah $aktif dari 4: ${_nama[aktif - 1]}',
      excludeSemantics: true,
      child: AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 1; i <= 4; i++)
              Expanded(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: i < aktif
                          ? p.successTint
                          : i == aktif
                          ? p.primary
                          : p.navyTint,
                      child: i < aktif
                          ? Icon(AppIcons.check, size: 16, color: p.success)
                          : MediaQuery.withNoTextScaling(
                              child: Text(
                                '$i',
                                style: text.labelMedium?.copyWith(
                                  color: i == aktif ? p.onPrimary : p.navy,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _nama[i - 1],
                        style: text.labelSmall?.copyWith(
                          color: i < aktif
                              ? p.success
                              : i == aktif
                              ? p.primary
                              : p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
