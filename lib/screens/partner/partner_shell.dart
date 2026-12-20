import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/segera_hadir.dart';
import '../shared/akun_screen.dart';

/// Kerangka mitra terverifikasi: Beranda · Order · Pendapatan · Akun.
/// Isi Beranda (toggle Siap Terima Order, order masuk) dibangun di M4.
class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final profil = context.watch<AuthProvider>().profile;
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    final halaman = [
      Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Halo, ${profil?.firstName ?? ''}', style: text.headlineSmall),
                    Text(
                      'Mitra ${profil?.partnerType?.label ?? ''} · '
                      'rating ${profil?.ratingAvg.toStringAsFixed(1).replaceAll('.', ',') ?? '0'}',
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const Expanded(
                child: SegeraHadir(
                  icon: AppIcons.clipboardText,
                  judul: 'Siap Terima Order',
                  isi: 'Toggle online dan kartu order masuk hadir di M4.',
                ),
              ),
            ],
          ),
        ),
      ),
      const Scaffold(
        body: SegeraHadir(
          icon: AppIcons.clipboardText,
          judul: 'Order',
          isi: 'Order aktif dan riwayat order hadir di M4.',
        ),
      ),
      const Scaffold(
        body: SegeraHadir(
          icon: AppIcons.wallet,
          judul: 'Pendapatan',
          isi: 'Pendapatan bersih (90%) per hari dan minggu hadir di M5.',
        ),
      ),
      const AkunScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tab, children: halaman),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(AppIcons.house),
            selectedIcon: Icon(AppIconsFill.house),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(AppIcons.clipboardText),
            selectedIcon: Icon(AppIconsFill.clipboardText),
            label: 'Order',
          ),
          NavigationDestination(
            icon: Icon(AppIcons.wallet),
            selectedIcon: Icon(AppIconsFill.wallet),
            label: 'Pendapatan',
          ),
          NavigationDestination(
            icon: Icon(AppIcons.userCircle),
            selectedIcon: Icon(AppIconsFill.userCircle),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}
