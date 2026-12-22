import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../providers/auth_provider.dart';
import '../../providers/mitra_provider.dart';
import '../../services/location_service.dart';
import '../../services/mitra_service.dart';
import '../../services/notification_service.dart';
import '../../services/order_service.dart';
import '../shared/akun_screen.dart';
import 'beranda_mitra_screen.dart';
import 'order_mitra_screen.dart';
import 'pendapatan_screen.dart';

/// Kerangka mitra terverifikasi: Beranda · Order · Pendapatan · Akun.
class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  static const _tabOrder = 1;
  static const _tabPendapatan = 2;

  int _tab = 0;

  /// Naik setiap kali tab Order/Pendapatan dibuka, supaya order yang baru
  /// selesai langsung ikut terhitung (IndexedStack menyimpan isi lama).
  final _kunjungan = {_tabOrder: 0, _tabPendapatan: 0};

  void _pilihTab(int i) {
    setState(() {
      if (i != _tab && _kunjungan.containsKey(i)) {
        _kunjungan[i] = _kunjungan[i]! + 1;
      }
      _tab = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final halaman = [
      const BerandaMitraScreen(),
      OrderMitraScreen(key: ValueKey('order-${_kunjungan[_tabOrder]}')),
      PendapatanScreen(
        key: ValueKey('pendapatan-${_kunjungan[_tabPendapatan]}'),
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
          onDestinationSelected: _pilihTab,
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
