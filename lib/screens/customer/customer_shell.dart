import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/segera_hadir.dart';
import '../shared/akun_screen.dart';
import '../shared/izin_lokasi_screen.dart';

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
      _BerandaPelanggan(lokasi: context.read<LocationService>()),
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

/// Beranda pelanggan versi M2. Peta, kartu Pesanan Aktif, dan alur Darurat
/// dibangun di M3. Izin lokasi diminta di sini karena Beranda berisi peta.
class _BerandaPelanggan extends StatefulWidget {
  const _BerandaPelanggan({required this.lokasi});

  final LocationService lokasi;

  @override
  State<_BerandaPelanggan> createState() => _BerandaPelangganState();
}

class _BerandaPelangganState extends State<_BerandaPelanggan> {
  IzinLokasi? _izin; // null = sedang dicek
  bool _pilihManual = false;

  @override
  void initState() {
    super.initState();
    widget.lokasi.cekIzin().then((izin) {
      if (mounted) setState(() => _izin = izin);
    });
  }

  @override
  Widget build(BuildContext context) {
    final izin = _izin;
    if (izin == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (izin != IzinLokasi.diizinkan && !_pilihManual) {
      return Scaffold(
        body: IzinLokasiScreen(
          izinAwal: izin,
          lokasi: widget.lokasi,
          onDiizinkan: () => setState(() => _izin = IzinLokasi.diizinkan),
          // Pilih titik di peta dibangun di M3; sementara lanjut ke Beranda.
          onPilihManual: () => setState(() => _pilihManual = true),
        ),
      );
    }

    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final profil = context.watch<AuthProvider>().profile;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            Text('Halo, ${profil?.firstName ?? ''}', style: text.headlineSmall),
            const SizedBox(height: AppSpace.xxs),
            Text('Butuh apa hari ini?', style: text.bodyMedium?.copyWith(color: p.textSecondary)),
            const SizedBox(height: AppSpace.lg),
            _PintuLayanan(
              ikon: AppIconsFill.warningCircle,
              warnaIkon: p.danger,
              judul: 'Darurat',
              isi: 'Mogok atau ban bocor? Montir terdekat datang ke lokasimu.',
              onTap: () => tampilkanSegeraHadir(context, 'Panggil montir darurat'),
            ),
            const SizedBox(height: AppSpace.sm),
            _PintuLayanan(
              ikon: AppIcons.calendarCheck,
              warnaIkon: p.brand,
              judul: 'Servis Berkala',
              isi: 'Ganti oli dan servis rutin di rumah atau di dealer resmi.',
              onTap: () => tampilkanSegeraHadir(context, 'Servis Berkala'),
            ),
            const SizedBox(height: AppSpace.sm),
            _PintuLayanan(
              ikon: AppIcons.truck,
              warnaIkon: p.navy,
              judul: 'Derek',
              isi: 'Angkut kendaraan ke bengkel tujuanmu.',
              onTap: () => tampilkanSegeraHadir(context, 'Pesan derek'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PintuLayanan extends StatelessWidget {
  const _PintuLayanan({
    required this.ikon,
    required this.warnaIkon,
    required this.judul,
    required this.isi,
    required this.onTap,
  });

  final IconData ikon;
  final Color warnaIkon;
  final String judul;
  final String isi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(ikon, color: warnaIkon, size: 32),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul, style: text.titleMedium),
                Text(isi, style: text.bodySmall),
              ],
            ),
          ),
          Icon(AppIcons.caretRight, color: p.textSecondary),
        ],
      ),
    );
  }
}
