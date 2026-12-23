import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/baris_menu.dart';
import 'hapus_akun_screen.dart';
import 'kebijakan_privasi_screen.dart';

/// Layar 21 Pengaturan (pelanggan dan mitra): Tema Aplikasi, izin HP, Kebijakan
/// Privasi, dan Hapus Akun.
/// Hanya memuat pengaturan yang benar-benar berfungsi.
class PengaturanScreen extends StatefulWidget {
  const PengaturanScreen({super.key});

  @override
  State<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends State<PengaturanScreen>
    with WidgetsBindingObserver {
  IzinLokasi? _izinLokasi;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cekIzin();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Izin bisa berubah di Pengaturan HP, jadi dicek lagi saat kembali.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cekIzin();
  }

  Future<void> _cekIzin() async {
    try {
      final izin = await context.read<LocationService>().cekIzin();
      if (mounted) setState(() => _izinLokasi = izin);
    } catch (_) {
      // Status izin hanya pelengkap; barisnya tetap bisa ditekan.
    }
  }

  Future<void> _aturLokasi() async {
    final lokasi = context.read<LocationService>();
    switch (_izinLokasi) {
      case IzinLokasi.belumDiizinkan:
        await lokasi.mintaIzin();
        await _cekIzin();
      case IzinLokasi.gpsMati:
        await lokasi.bukaPengaturanLokasi();
      case IzinLokasi.diizinkan || IzinLokasi.ditolakPermanen || null:
        await lokasi.bukaPengaturanAplikasi();
    }
  }

  void _buka(Widget layar) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => layar));

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bukaPengaturanHp = context
        .read<LocationService>()
        .bukaPengaturanAplikasi;
    final (String? statusLokasi, Color? warnaLokasi) = switch (_izinLokasi) {
      null => (null, null),
      IzinLokasi.diizinkan => ('Diizinkan', p.success),
      IzinLokasi.gpsMati => ('GPS mati', p.danger),
      IzinLokasi.belumDiizinkan ||
      IzinLokasi.ditolakPermanen => ('Belum diizinkan', p.danger),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          const KelompokMenu(judul: 'Tampilan', isi: [_PilihTema()]),
          KelompokMenu(
            judul: 'Lokasi & Izin',
            isi: [
              BarisMenu(
                ikon: AppIcons.mapPin,
                judul: 'Izin Lokasi',
                keterangan: 'Supaya montir menemukan posisimu',
                nilai: statusLokasi,
                warnaNilai: warnaLokasi,
                onTap: _aturLokasi,
              ),
              BarisMenu(
                ikon: AppIcons.camera,
                judul: 'Izin Kamera',
                keterangan: 'Untuk foto kerusakan dan bukti pekerjaan',
                nilai: 'Atur di HP',
                onTap: bukaPengaturanHp,
              ),
              BarisMenu(
                ikon: AppIcons.bell,
                judul: 'Izin Notifikasi',
                keterangan: 'Kabar status pesanan dan order masuk',
                nilai: 'Atur di HP',
                onTap: bukaPengaturanHp,
              ),
            ],
          ),
          KelompokMenu(
            judul: 'Privasi & Akun',
            isi: [
              BarisMenu(
                ikon: AppIcons.shieldCheck,
                judul: 'Kebijakan Privasi',
                onTap: () => _buka(const KebijakanPrivasiScreen()),
              ),
              BarisMenu(
                ikon: AppIcons.trash,
                judul: 'Hapus Akun',
                keterangan: 'Hapus akun dan data pribadimu selamanya',
                onTap: () => _buka(const HapusAkunScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Tema Aplikasi": tiga kartu pratinjau. Tema baru berlaku langsung.
class _PilihTema extends StatelessWidget {
  const _PilihTema();

  static const _pilihan = [
    (ThemeMode.light, 'Terang', AppIcons.sun),
    (ThemeMode.dark, 'Gelap', AppIcons.moon),
    (ThemeMode.system, 'Ikuti Sistem', AppIcons.circleHalf),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tema = context.watch<ThemeProvider>();
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.palette, size: 22, color: p.navy),
              const SizedBox(width: AppSpace.sm),
              Text('Tema Aplikasi', style: text.titleSmall),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (mode, label, ikon) in _pilihan) ...[
                  if (mode != ThemeMode.light)
                    const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: _KartuTema(
                      mode: mode,
                      label: label,
                      ikon: ikon,
                      dipilih: tema.mode == mode,
                      onTap: () => tema.setMode(mode),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            'Ikuti Sistem menyesuaikan dengan pengaturan HP kamu.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _KartuTema extends StatelessWidget {
  const _KartuTema({
    required this.mode,
    required this.label,
    required this.ikon,
    required this.dipilih,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData ikon;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final warna = dipilih ? p.primary : p.textSecondary;
    return Semantics(
      selected: dipilih,
      button: true,
      child: Material(
        color: dipilih ? p.brandTint : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: dipilih ? p.brand : p.border,
            width: dipilih ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.xxs,
              vertical: AppSpace.sm,
            ),
            child: Column(
              children: [
                _MiniHp(mode: mode),
                const SizedBox(height: AppSpace.xs),
                // Terpilih ditandai centang, bukan warna saja.
                Icon(
                  dipilih ? AppIconsFill.checkCircle : ikon,
                  size: 18,
                  color: warna,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: text.labelSmall?.copyWith(color: warna),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gambar HP kecil dengan warna tema; Ikuti Sistem = separuh terang & gelap.
class _MiniHp extends StatelessWidget {
  const _MiniHp({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    final palet = switch (mode) {
      ThemeMode.light => const [AppPalette.light],
      ThemeMode.dark => const [AppPalette.dark],
      ThemeMode.system => const [AppPalette.light, AppPalette.dark],
    };
    return Container(
      width: 40,
      height: 56,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppPalette.of(context).textSecondary),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in palet)
            Expanded(
              child: ColoredBox(
                color: w.background,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final garis in [w.navy, w.border, w.brand])
                      Container(
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: garis,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
