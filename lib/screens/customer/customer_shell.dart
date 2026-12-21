import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../widgets/segera_hadir.dart';
import '../shared/akun_screen.dart';
import 'beranda_pelanggan_screen.dart';

/// Kerangka pelanggan: Beranda · Pesanan · Garasi · Akun (maks. 4 tab).
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final halaman = [
      const BerandaPelangganScreen(),
      const Scaffold(
        body: SegeraHadir(
          icon: AppIcons.receipt,
          judul: 'Belum ada pesanan',
          isi: 'Mogok? Tekan Darurat di Beranda. Riwayat pesanan lengkap hadir di M5.',
        ),
      ),
      const Scaffold(
        body: SegeraHadir(
          icon: AppIcons.garage,
          judul: 'Garasi',
          isi: 'Tambahkan kendaraan supaya montir tahu motormu. Hadir di M5.',
        ),
      ),
      const AkunScreen(),
    ];

    return Scaffold(
      // IndexedStack menjaga isi tiap tab saat berpindah tab.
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
            icon: Icon(AppIcons.receipt),
            selectedIcon: Icon(AppIconsFill.receipt),
            label: 'Pesanan',
          ),
          NavigationDestination(
            icon: Icon(AppIcons.garage),
            selectedIcon: Icon(AppIconsFill.garage),
            label: 'Garasi',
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
