import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../models/profile.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/konfirmasi_keluar.dart';
import 'pratinjau_tema_screen.dart';

/// Tab Akun (layar 11 pelanggan / 12 mitra), versi M2: identitas akun,
/// pilihan tema, dan Keluar. Isi lengkap menyusul di M5.
class AkunScreen extends StatelessWidget {
  const AkunScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final profil = context.watch<AuthProvider>().profile;
    if (profil == null) return const SizedBox.shrink();

    final peran = switch (profil.role) {
      UserRole.customer => 'Pelanggan',
      UserRole.partner => 'Mitra ${profil.partnerType?.label ?? ''}'.trim(),
      UserRole.admin => 'Admin',
    };
    final inisial = profil.firstName.isEmpty ? '?' : profil.firstName[0].toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Akun')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: p.brandTint,
                  child: Text(inisial, style: text.headlineSmall?.copyWith(color: p.primary)),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profil.fullName, style: text.titleMedium),
                      Text(peran, style: text.bodySmall),
                      if (profil.phone != null) Text(profil.phone!, style: text.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          AppCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PratinjauTemaScreen()),
            ),
            child: Row(
              children: [
                Icon(AppIcons.palette, color: p.navy),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Text('Tema Aplikasi', style: text.titleSmall)),
                Icon(AppIcons.caretRight, color: p.textSecondary),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          OutlinedButton.icon(
            onPressed: () => konfirmasiKeluar(context),
            icon: const Icon(AppIcons.signOut),
            label: const Text('Keluar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.danger,
              side: BorderSide(color: p.danger),
            ),
          ),
        ],
      ),
    );
  }
}
