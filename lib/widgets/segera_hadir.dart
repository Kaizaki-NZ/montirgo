import 'package:flutter/material.dart';

import '../core/colors.dart';
import '../core/theme.dart';
import 'icon_tile.dart';

/// Penanda sementara untuk bagian yang dibangun di milestone berikutnya.
/// Bentuknya sama dengan state kosong: ikon + kalimat jelas.
class SegeraHadir extends StatelessWidget {
  const SegeraHadir({super.key, required this.icon, required this.judul, required this.isi});

  final IconData icon;
  final String judul;
  final String isi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(icon: icon, size: 96, tone: IconTileTone.navy),
            const SizedBox(height: AppSpace.md),
            Text(judul, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xxs),
            Text(
              isi,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// SnackBar untuk tombol yang fiturnya belum dibangun.
void tampilkanSegeraHadir(BuildContext context, String fitur) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$fitur segera hadir.')));
}
