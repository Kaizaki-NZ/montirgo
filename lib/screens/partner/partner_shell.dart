import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../providers/auth_provider.dart';
import '../../providers/mitra_provider.dart';
import '../../services/location_service.dart';
import '../../services/mitra_service.dart';
import '../../services/notification_service.dart';
import '../../services/order_service.dart';
import '../../widgets/segera_hadir.dart';
import '../shared/akun_screen.dart';
import 'beranda_mitra_screen.dart';
import 'order_mitra_screen.dart';

/// Kerangka mitra terverifikasi: Beranda · Order · Pendapatan · Akun.
class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final halaman = [
      const BerandaMitraScreen(),
      const OrderMitraScreen(),
      const Scaffold(
        body: SegeraHadir(
          icon: AppIcons.wallet,
          judul: 'Pendapatan',
          isi: 'Pendapatan bersih (90%) per hari dan minggu hadir di M5.',
        ),
      ),
      const AkunScreen(),
    ];

    final profil = context.read<AuthProvider>().profile!;
    // MitraProvider dipakai Beranda & tab Order; hidup selama shell terbuka.
    return ChangeNotifierProvider(
      create: (context) => MitraProvider(
        pesanan: context.read<OrderService>(),
        mitra: context.read<MitraService>(),
        lokasi: context.read<LocationService>(),
        notifikasi: context.read<NotificationService>(),
        profil: profil,
      )..mulai(),
      child: Scaffold(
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
      ),
    );
  }
}
