import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/pesan_lokasi.dart';
import '../../core/theme.dart';
import '../../models/kontak_darurat.dart';
import '../../models/order.dart';
import '../../providers/data_pribadi_provider.dart';
import '../../services/bagikan_service.dart';
import '../../services/location_service.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import 'kontak_darurat_screen.dart';

/// Tombol SOS bulat di peta Lacak (layar 15). Hanya membuka sheet Keamanan;
/// tidak ada yang dihubungi sebelum pengguna memilih di sana.
class TombolSos extends StatelessWidget {
  const TombolSos({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      // Merah terang di kedua tema supaya teks putihnya tetap terbaca.
      backgroundColor: AppPalette.light.danger,
      foregroundColor: Colors.white,
      fixedSize: const Size.square(56),
      minimumSize: const Size.square(56),
      padding: EdgeInsets.zero,
      shape: const CircleBorder(),
      elevation: 2,
    ),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SheetKeamanan(order: order),
    ),
    child: const Text(
      'SOS',
      semanticsLabel: 'SOS, buka menu keamanan',
      textScaler: TextScaler.noScaling, // tombol bulat berukuran tetap
    ),
  );
}

class SheetKeamanan extends StatefulWidget {
  const SheetKeamanan({super.key, required this.order});

  final Order order;

  @override
  State<SheetKeamanan> createState() => _SheetKeamananState();
}

class _SheetKeamananState extends State<SheetKeamanan> {
  /// Sampai GPS menjawab, titik jemput sudah bisa dikirim: dalam keadaan
  /// darurat tombolnya tidak boleh menunggu.
  late LatLng _titik = widget.order.titikJemput;
  bool _gps = false;
  bool _mencari = true;
  bool _tersalin = false;
  String? _galat;

  String get _pesan =>
      pesanLokasi(widget.order, _titik, waktu: clock.now(), gps: _gps);

  @override
  void initState() {
    super.initState();
    _cariPosisi();
    // Microtask: bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<KontakDaruratProvider>().muatBilaPerlu);
  }

  Future<void> _cariPosisi() async {
    LatLng? titik;
    try {
      titik = await context.read<LocationService>().posisiSaatIni();
    } catch (_) {
      // Tanpa GPS, titik jemput tetap dipakai dan ditulis apa adanya.
    }
    if (!mounted) return;
    setState(() {
      _mencari = false;
      if (titik == null) return;
      _titik = titik;
      _gps = true;
      _tersalin = false;
    });
  }

  Future<void> _coba(Future<bool> Function() aksi, String galat) async {
    setState(() => _galat = null);
    bool berhasil;
    try {
      berhasil = await aksi();
    } catch (_) {
      berhasil = false;
    }
    if (!berhasil && mounted) setState(() => _galat = galat);
  }

  void _telepon(String nomor) => _coba(
    () => context.read<BagikanService>().telepon(nomor),
    'Aplikasi telepon tidak bisa dibuka. Tekan $nomor secara manual.',
  );

  void _kirimKe(KontakDarurat k) => _coba(
    () => context.read<BagikanService>().whatsapp(k.hp, _pesan),
    'WhatsApp tidak bisa dibuka. Pakai tombol Bagikan, atau telepon ${k.nama}.',
  );

  void _bagikan() => _coba(() async {
    await context.read<BagikanService>().teks(_pesan);
    return true;
  }, 'Menu Bagikan tidak bisa dibuka. Pakai Salin Tautan.');

  Future<void> _salin() async {
    await Clipboard.setData(ClipboardData(text: tautanPeta(_titik)));
    if (mounted) setState(() => _tersalin = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final kontak = context.watch<KontakDaruratProvider>();
    final daftar = kontak.daftar;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.pageMargin,
              ),
              children: [
                Text('Bagikan Lokasi', style: text.headlineSmall),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  'Kirim posisimu dan nama ${widget.order.sebutanMitra.toLowerCase()} '
                  'ke keluarga atau teman.',
                  style: text.bodyMedium?.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: AppSpace.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      Icon(AppIcons.mapPin, size: 20, color: p.brand),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(
                        child: Text(
                          _gps
                              ? 'Posisimu saat ini. Tautannya tidak ikut bergerak, '
                                    'jadi kirim ulang bila kamu berpindah.'
                              : _mencari
                              ? 'Mencari posisimu… Sementara itu yang dikirim '
                                    'titik jemput.'
                              : 'GPS belum ditemukan. Yang dikirim titik jemput '
                                    'pesananmu.',
                          style: text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _bagikan,
                        icon: const Icon(AppIcons.shareNetwork),
                        label: const Text('Bagikan'),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _salin,
                        icon: Icon(_tersalin ? AppIcons.check : AppIcons.copy),
                        label: Text(_tersalin ? 'Tersalin' : 'Salin Tautan'),
                      ),
                    ),
                  ],
                ),
                const FieldLabel('Kontak Darurat'),
                if (daftar == null && kontak.galat == null)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpace.sm),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (daftar == null) ...[
                  ErrorBanner(pesan: kontak.galat!),
                  const SizedBox(height: AppSpace.xs),
                  OutlinedButton(
                    onPressed: kontak.muat,
                    child: const Text('Coba Lagi'),
                  ),
                ] else ...[
                  for (final k in daftar) ...[
                    _BarisKontak(
                      kontak: k,
                      onTelepon: () => _telepon(k.hp),
                      onKirim: () => _kirimKe(k),
                    ),
                    const SizedBox(height: AppSpace.xs),
                  ],
                  if (daftar.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.xs),
                      child: Text(
                        'Belum ada kontak. Simpan nomor keluarga supaya lokasimu '
                        'terkirim dengan satu ketukan.',
                        style: text.bodySmall,
                      ),
                    ),
                  if (!kontak.penuh)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const UbahKontakScreen(),
                          ),
                        ),
                        icon: const Icon(AppIcons.plus),
                        label: const Text('Tambah Kontak'),
                      ),
                    ),
                ],
                if (_galat != null) ...[
                  const SizedBox(height: AppSpace.xs),
                  ErrorBanner(pesan: _galat!),
                ],
              ],
            ),
          ),
          // Di luar daftar yang digulir: 112 harus selalu terlihat.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.pageMargin,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpace.sm),
                OutlinedButton.icon(
                  onPressed: () => _telepon('112'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.danger),
                  ),
                  icon: const Icon(AppIcons.phoneCall),
                  label: const Text('Telepon 112'),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '112 belum aktif di semua daerah. Bila tidak tersambung: polisi '
                  '110, ambulans 119.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
                const SizedBox(height: AppSpace.md),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarisKontak extends StatelessWidget {
  const _BarisKontak({
    required this.kontak,
    required this.onTelepon,
    required this.onKirim,
  });

  final KontakDarurat kontak;
  final VoidCallback onTelepon;
  final VoidCallback onKirim;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.sm,
        AppSpace.xs,
        AppSpace.xs,
        AppSpace.xs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kontak.nama, style: text.titleSmall),
                Text(kontak.hp, style: text.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Telepon ${kontak.nama}',
            onPressed: onTelepon,
            icon: const Icon(AppIcons.phone),
          ),
          TextButton(
            onPressed: onKirim,
            style: TextButton.styleFrom(backgroundColor: p.brandTint),
            child: Text(
              'Kirim Lokasi',
              semanticsLabel: 'Kirim lokasi ke ${kontak.nama}',
            ),
          ),
        ],
      ),
    );
  }
}
