import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/theme.dart';
import '../../services/location_service.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/primary_button.dart';

/// Layar 26 Izin Lokasi: tampil saat peta pertama dibuka dan izin belum ada.
/// Menjelaskan alasan lalu meminta izin; bila ditolak, tetap ada jalan keluar
/// "Pilih Lokasi Manual" (tidak ada lokasi default tetap).
class IzinLokasiScreen extends StatefulWidget {
  const IzinLokasiScreen({
    super.key,
    required this.izinAwal,
    required this.onDiizinkan,
    required this.onPilihManual,
    this.lokasi,
  });

  final IzinLokasi izinAwal;
  final VoidCallback onDiizinkan;
  final VoidCallback onPilihManual;

  /// Bisa diganti di tes. Null = LocationService sungguhan.
  final LocationService? lokasi;

  @override
  State<IzinLokasiScreen> createState() => _IzinLokasiScreenState();
}

class _IzinLokasiScreenState extends State<IzinLokasiScreen> with WidgetsBindingObserver {
  late final LocationService _lokasi = widget.lokasi ?? LocationService();
  late IzinLokasi _izin = widget.izinAwal;
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Saat kembali dari Pengaturan HP, cek ulang izinnya.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cekUlang();
  }

  Future<void> _cekUlang() async {
    final izin = await _lokasi.cekIzin();
    if (!mounted) return;
    if (izin == IzinLokasi.diizinkan) {
      widget.onDiizinkan();
    } else {
      setState(() => _izin = izin);
    }
  }

  Future<void> _tombolUtama() async {
    setState(() => _memproses = true);
    switch (_izin) {
      case IzinLokasi.belumDiizinkan:
        final izin = await _lokasi.mintaIzin();
        if (!mounted) return;
        if (izin == IzinLokasi.diizinkan) {
          widget.onDiizinkan();
          return;
        }
        setState(() => _izin = izin);
      case IzinLokasi.ditolakPermanen:
        await _lokasi.bukaPengaturanAplikasi();
      case IzinLokasi.gpsMati:
        await _lokasi.bukaPengaturanLokasi();
      case IzinLokasi.diizinkan:
        widget.onDiizinkan();
        return;
    }
    if (mounted) setState(() => _memproses = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    final (String judul, String isi, String tombol) = switch (_izin) {
      IzinLokasi.gpsMati => (
          'GPS kamu sedang mati',
          'Nyalakan lokasi di HP supaya montir tahu titik jemputmu.',
          'Nyalakan GPS',
        ),
      IzinLokasi.ditolakPermanen => (
          'Akses lokasi ditolak',
          'Izinkan lokasi untuk MontirGo di Pengaturan HP, lalu kembali ke sini.',
          'Buka Pengaturan',
        ),
      _ => (
          'Izinkan akses lokasi',
          'MontirGo memakai lokasimu untuk mencari montir terdekat dan memandu montir ke tempatmu.',
          'Izinkan Akses Lokasi',
        ),
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        child: Column(
          children: [
            const Spacer(),
            IconTile(icon: AppIcons.mapPin, size: 128),
            const SizedBox(height: AppSpace.xl),
            Text(judul, style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.sm),
            Text(
              isi,
              style: text.bodyLarge?.copyWith(color: p.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(AppIcons.shieldCheck, size: 18, color: p.textSecondary),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(
                    'Lokasimu hanya dibagikan ke mitra yang menangani pesananmu.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
            const Spacer(),
            PrimaryButton(label: tombol, isLoading: _memproses, onPressed: _tombolUtama),
            const SizedBox(height: AppSpace.xs),
            TextButton(
              onPressed: _memproses ? null : widget.onPilihManual,
              child: const Text('Pilih Lokasi Manual'),
            ),
          ],
        ),
      ),
    );
  }
}
