import 'package:flutter/material.dart';
import '../../core/app_icons.dart';
import 'package:provider/provider.dart';

import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';

/// Layar sementara M0: memeriksa tema & widget dasar di HP sungguhan
/// (terang/gelap, ukuran teks, warna). Diganti AuthGate di M2.
class PratinjauTemaScreen extends StatefulWidget {
  const PratinjauTemaScreen({super.key});

  @override
  State<PratinjauTemaScreen> createState() => _PratinjauTemaScreenState();
}

class _PratinjauTemaScreenState extends State<PratinjauTemaScreen> {
  bool _sedangMemuat = false;
  bool _siapTerimaOrder = true;

  Future<void> _cobaTombol() async {
    setState(() => _sedangMemuat = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _sedangMemuat = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tombol utama berfungsi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('MontirGo · Pratinjau Tema')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text('Tema Aplikasi', style: text.labelMedium),
          const SizedBox(height: AppSpace.xs),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.light, label: Text('Terang')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Gelap')),
              ButtonSegment(value: ThemeMode.system, label: Text('Ikuti Sistem')),
            ],
            selected: {themeProvider.mode},
            onSelectionChanged: (pilihan) => themeProvider.setMode(pilihan.first),
          ),
          const SizedBox(height: AppSpace.xs),
          Text('Ikuti Sistem menyesuaikan dengan pengaturan HP kamu.', style: text.bodySmall),
          const SizedBox(height: AppSpace.lg),

          // Kartu aktif (contoh Pesanan Aktif di Beranda).
          AppCard(
            isActive: true,
            child: Row(
              children: [
                Icon(AppIcons.motorcycle, color: p.brand, size: 24),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Montir menuju lokasimu', style: text.titleMedium),
                      Text('Budi Santoso · tiba ${formatMenit(5)}', style: text.bodySmall),
                    ],
                  ),
                ),
                const StatusChip(label: 'Darurat', tone: ChipTone.danger),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),

          // Kartu biasa dengan rincian biaya (angka tabular, rata kanan).
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estimasi biaya', style: text.titleMedium),
                const SizedBox(height: AppSpace.xs),
                _BarisHarga(label: 'Paket ban bocor', nilai: formatRupiah(50000)),
                _BarisHarga(label: 'Biaya jarak (${formatJarak(1.6)})', nilai: formatRupiah(6000)),
                const Divider(height: AppSpace.lg),
                _BarisHarga(label: 'Total estimasi', nilai: formatRupiah(56000), tebal: true),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),

          // Header mitra: switch oranye + pendapatan bersih hijau.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Siap Terima Order', style: text.titleSmall),
                  subtitle: Text('Kamu menerima order di sekitarmu', style: text.bodySmall),
                  value: _siapTerimaOrder,
                  onChanged: (v) => setState(() => _siapTerimaOrder = v),
                ),
                Text('Estimasi pendapatanmu', style: text.bodySmall),
                Text(
                  formatRentangRupiah(45000, 108000),
                  style: text.displaySmall?.copyWith(
                    color: p.success,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text('Sudah dipotong biaya aplikasi 10%', style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),

          const Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              StatusChip(label: 'Diterima', tone: ChipTone.success),
              StatusChip(label: 'Servis Berkala', tone: ChipTone.brand),
              StatusChip(label: 'Dealer Resmi', tone: ChipTone.navy),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          const TextField(decoration: InputDecoration(hintText: 'Contoh: Ban belakang kempes')),
          const SizedBox(height: AppSpace.lg),
          OutlinedButton(onPressed: () {}, child: const Text('Batalkan Pencarian')),
          const SizedBox(height: AppSpace.sm),
          PrimaryButton(
            label: 'Cari Montir Terdekat',
            loadingLabel: 'Mencari…',
            isLoading: _sedangMemuat,
            onPressed: _cobaTombol,
          ),
        ],
      ),
    );
  }
}

class _BarisHarga extends StatelessWidget {
  const _BarisHarga({required this.label, required this.nilai, this.tebal = false});

  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final gaya = tebal ? text.titleSmall : text.bodyMedium;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: gaya)),
          Text(nilai, style: gaya?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}
