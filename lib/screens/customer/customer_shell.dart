import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../providers/garasi_provider.dart';
import '../../providers/tiket_dealer_provider.dart';
import '../../services/vehicle_service.dart';
import '../shared/akun_screen.dart';
import 'beranda_pelanggan_screen.dart';
import 'garasi/garasi_screen.dart';
import 'pesanan_screen.dart';

/// Kerangka pelanggan: Beranda · Pesanan · Garasi · Akun (maks. 4 tab).
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  static const _tabPesanan = 1;
  static const _tabGarasi = 2;

  int _tab = 0;

  /// Naik setiap kali tab Pesanan dibuka, supaya daftarnya dimuat ulang
  /// (status pesanan bisa berubah saat pengguna di tab lain).
  int _kunjunganPesanan = 0;

  late final _garasi = GarasiProvider(context.read<VehicleService>())..muat();
  late final _tiket = context.read<TiketDealerProvider>();
  late int _selesaiTercatat = _tiket.jumlahSelesai;
  late int _mintaTercatat = _tiket.mintaPesanan;

  @override
  void initState() {
    super.initState();
    _tiket.addListener(_tiketBerubah);
  }

  @override
  void dispose() {
    _tiket.removeListener(_tiketBerubah);
    _garasi.dispose();
    super.dispose();
  }

  /// Kabar dari tiket dealer: "Lihat Pesanan" ditekan, atau servis selesai
  /// sehingga jatah gratis dan odometer di Garasi berubah.
  void _tiketBerubah() {
    if (_tiket.jumlahSelesai != _selesaiTercatat) {
      _selesaiTercatat = _tiket.jumlahSelesai;
      _garasi.muat();
    }
    if (_tiket.mintaPesanan != _mintaTercatat) {
      _mintaTercatat = _tiket.mintaPesanan;
      _pilihTab(_tabPesanan);
    }
  }

  void _pilihTab(int i) {
    // Servis yang baru selesai mengubah km dan pengingatnya.
    if (i == _tabGarasi && _tab != _tabGarasi) _garasi.muat();
    setState(() {
      if (i == _tabPesanan && _tab != _tabPesanan) _kunjunganPesanan++;
      _tab = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final halaman = [
      BerandaPelangganScreen(onBukaGarasi: () => _pilihTab(_tabGarasi)),
      PesananScreen(key: ValueKey(_kunjunganPesanan)),
      const GarasiScreen(),
      const AkunScreen(),
    ];

    // Garasi dipakai tab Garasi dan Beranda; layar yang dibuka lewat
    // Navigator (route lain) tidak memakainya, cukup memuat ulang setelahnya.
    return ChangeNotifierProvider.value(
      value: _garasi,
      child: Scaffold(
        // IndexedStack menjaga isi tiap tab saat berpindah tab.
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
      ),
    );
  }
}
