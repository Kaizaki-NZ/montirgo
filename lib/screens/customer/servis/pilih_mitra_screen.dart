import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/mitra_terdekat.dart';
import '../../../models/order.dart';
import '../../../models/permintaan_servis.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/favorit_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../providers/servis_provider.dart';
import '../../../services/order_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/chip_pilihan.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/pilih_metode_bayar.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';
import '../../../widgets/tombol_favorit.dart';
import 'permintaan_terkirim_screen.dart';

enum _Urutan {
  terdekat('Terdekat'),
  rating('Rating Tertinggi');

  const _Urutan(this.label);

  final String label;
}

/// Layar 14 Pilih Mitra: mitra online di sekitar yang mengerjakan paket ini.
/// Harganya sama untuk semua mitra, jadi pembandingnya jarak dan rating.
class PilihMitraScreen extends StatefulWidget {
  const PilihMitraScreen({super.key});

  @override
  State<PilihMitraScreen> createState() => _PilihMitraScreenState();
}

class _PilihMitraScreenState extends State<PilihMitraScreen> {
  _Urutan _urutan = _Urutan.terdekat;

  @override
  void initState() {
    super.initState();
    // Microtask: muat() bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<FavoritProvider>().muat);
  }

  /// [diminta] (dari Mitra Favorit) selalu teratas.
  List<MitraTerdekat> _urutkan(List<MitraTerdekat> daftar, String? diminta) {
    final hasil = [...daftar];
    if (_urutan == _Urutan.rating) {
      hasil.sort((a, b) {
        final r = b.rating.compareTo(a.rating);
        return r != 0 ? r : a.jarakKm.compareTo(b.jarakKm);
      });
    }
    return [
      ...hasil.where((m) => m.id == diminta),
      ...hasil.where((m) => m.id != diminta),
    ];
  }

  Future<void> _pilih(MitraTerdekat mitra) async {
    final servis = context.read<ServisProvider>();
    final permintaan = servis.permintaan(mitra);
    if (permintaan == null) {
      // Form terlalu lama terbuka sampai jam yang dipilih tidak berlaku lagi.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jadwal itu sudah terlalu dekat. Pilih jam lain.'),
        ),
      );
      Navigator.of(context).pop();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SheetKonfirmasi(permintaan: permintaan),
    );
  }

  @override
  Widget build(BuildContext context) {
    final servis = context.watch<ServisProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final diminta = servis.mitraDiminta;
    final daftar = _urutkan(servis.mitra, diminta?.id);
    final dimintaAda = daftar.any((m) => m.id == diminta?.id);
    final jadwal = servis.jadwal;

    return Scaffold(
      appBar: AppBar(title: const Text('Pilih Mitra')),
      body: RefreshIndicator(
        onRefresh: servis.muatMitra,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          children: [
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${servis.paket?.namaKendala} • '
                          '${servis.kendaraan?.nama}',
                          style: text.titleSmall,
                        ),
                        Text(
                          [
                            if (jadwal != null) formatJadwal(jadwal),
                            if (servis.estimasi != null)
                              formatRupiah(servis.estimasi!),
                          ].join(' • '),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Ubah'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (servis.memuatMitra)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (servis.galatMitra != null) ...[
              ErrorBanner(pesan: servis.galatMitra!),
              const SizedBox(height: AppSpace.sm),
              OutlinedButton(
                onPressed: servis.muatMitra,
                child: const Text('Coba Lagi'),
              ),
            ] else if (daftar.isEmpty)
              _Kosong(onMuatUlang: servis.muatMitra)
            else ...[
              if (diminta != null && !dimintaAda) ...[
                Text(
                  '${diminta.nama} sedang tidak bisa mengerjakan servis ini di '
                  'lokasimu. Pilih mitra lain, atau coba lagi nanti.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpace.md),
              ],
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: [
                  for (final u in _Urutan.values)
                    ChipPilihan(
                      label: u.label,
                      dipilih: u == _urutan,
                      onTap: () => setState(() => _urutan = u),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                'Harga paket sama untuk semua mitra.',
                style: text.bodySmall?.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: AppSpace.sm),
              for (final m in daftar) ...[
                _KartuMitra(
                  mitra: m,
                  diminta: m.id == diminta?.id,
                  onPilih: () => _pilih(m),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _KartuMitra extends StatelessWidget {
  const _KartuMitra({
    required this.mitra,
    required this.diminta,
    required this.onPilih,
  });

  final MitraTerdekat mitra;

  /// Dipilih dari daftar Mitra Favorit: kartunya ditonjolkan.
  final bool diminta;
  final VoidCallback onPilih;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final m = mitra;
    return AppCard(
      isActive: diminta,
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: p.navyTint,
                child: Text(
                  m.nama.isEmpty ? '?' : m.nama[0].toUpperCase(),
                  style: text.titleMedium?.copyWith(color: p.navy),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.nama, style: text.titleMedium),
                    const SizedBox(height: AppSpace.xxs),
                    StatusChip(label: m.tipe.label, tone: ChipTone.navy),
                  ],
                ),
              ),
              TombolFavorit(mitraId: m.id, nama: m.nama),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (m.jumlahUlasan > 0) ...[
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(
                            AppIconsFill.star,
                            size: 16,
                            color: p.brand,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' ${formatRating(m.rating)} '
                              '(${m.jumlahUlasan} ulasan)',
                        ),
                      ] else
                        const TextSpan(text: 'Belum ada ulasan'),
                      TextSpan(text: ' • ${formatJarak(m.jarakKm)}'),
                    ],
                  ),
                  style: text.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, AppSpace.touchTarget),
                ),
                onPressed: onPilih,
                child: Text('Pilih', semanticsLabel: 'Pilih ${m.nama}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Kosong extends StatelessWidget {
  const _Kosong({required this.onMuatUlang});

  final VoidCallback onMuatUlang;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        children: [
          const IconTile(
            icon: AppIcons.usersThree,
            size: 96,
            tone: IconTileTone.navy,
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            'Belum ada mitra online di sekitarmu',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Coba lagi sebentar lagi, atau ubah lokasi servisnya. Isianmu '
            'tidak hilang.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          OutlinedButton(
            onPressed: onMuatUlang,
            child: const Text('Cari Lagi'),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan terakhir sebelum permintaan dikirim ke mitra.
class _SheetKonfirmasi extends StatefulWidget {
  const _SheetKonfirmasi({required this.permintaan});

  final PermintaanServis permintaan;

  @override
  State<_SheetKonfirmasi> createState() => _SheetKonfirmasiState();
}

class _SheetKonfirmasiState extends State<_SheetKonfirmasi> {
  bool _mengirim = false;
  String? _galat;
  PaymentMethod? _metode;

  Future<void> _kirim() async {
    final id = context.read<AuthProvider>().profile?.id;
    final metode = _metode;
    if (id == null || metode == null) return;
    final navigator = Navigator.of(context);
    final aktif = context.read<PesananAktifProvider>();
    setState(() {
      _mengirim = true;
      _galat = null;
    });
    try {
      final order = await context.read<OrderService>().buatServis(
        widget.permintaan,
        customerId: id,
        metode: metode,
      );
      aktif.muat();
      // Pesanan sudah dibuat: kembali dari sini langsung ke Beranda/Pesanan.
      await navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => PermintaanTerkirimScreen(
            order: order,
            mitra: widget.permintaan.mitra,
          ),
        ),
        (r) => r.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mengirim = false;
        _galat = pesanError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final r = widget.permintaan;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          0,
          AppSpace.pageMargin,
          AppSpace.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Kirim permintaan ke ${r.mitra.nama}?',
              style: text.headlineSmall,
            ),
            const SizedBox(height: AppSpace.sm),
            _Baris('Paket', r.paket.namaKendala),
            _Baris('Kendaraan', r.kendaraan.nama),
            _Baris('Jadwal', formatJadwal(r.jadwal)),
            _Baris('Estimasi', formatRupiah(r.estimasi)),
            const SizedBox(height: AppSpace.sm),
            PilihMetodeBayar.saatMemesan(
              dipilih: _metode,
              onPilih: (m) => setState(() => _metode = m),
              estimasi: r.estimasi,
              mitra: 'mitra',
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Mitra punya waktu 2 jam untuk menjawab. Bila ditolak atau tidak '
              'dijawab, dana digital dikembalikan penuh.',
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
            if (_galat != null) ...[
              const SizedBox(height: AppSpace.sm),
              ErrorBanner(pesan: _galat!),
            ],
            const SizedBox(height: AppSpace.md),
            PrimaryButton(
              label: _metode == PaymentMethod.digital
                  ? 'Bayar & Kirim Permintaan'
                  : 'Kirim Permintaan',
              icon: AppIcons.paperPlaneTilt,
              isLoading: _mengirim,
              loadingLabel: 'Mengirim…',
              onPressed: _metode == null ? null : _kirim,
            ),
          ],
        ),
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai);

  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              nilai,
              textAlign: TextAlign.right,
              style: text.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
