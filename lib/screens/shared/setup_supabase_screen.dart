import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/icon_tile.dart';

/// Tampil bila aplikasi dijalankan tanpa env.json (kunci Supabase kosong).
/// Hanya untuk pengembang; aplikasi demo selalu dibangun dengan env.json.
class SetupSupabaseScreen extends StatelessWidget {
  const SetupSupabaseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mono = text.bodyMedium?.copyWith(fontFamily: kFontMono, color: p.navy);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            const SizedBox(height: AppSpace.xl),
            const Center(child: IconTile(icon: AppIcons.plugs, tone: IconTileTone.navy)),
            const SizedBox(height: AppSpace.lg),
            Text('Supabase belum diatur', style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xs),
            Text(
              'Aplikasi dijalankan tanpa kunci Supabase. Buat env.json di folder proyek, '
              'lalu jalankan ulang dengan perintah di bawah.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('env.json', style: text.titleSmall),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    '{\n  "SUPABASE_URL": "https://xxxx.supabase.co",\n'
                    '  "SUPABASE_ANON_KEY": "...",\n  "DEMO_PASSWORD": "..."\n}',
                    style: mono,
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text('Jalankan', style: text.titleSmall),
                  const SizedBox(height: AppSpace.xs),
                  Text('flutter run --dart-define-from-file=env.json', style: mono),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
