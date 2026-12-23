import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/invoice.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../services/bagikan_service.dart';
import '../../widgets/bar_bawah.dart';
import '../../widgets/logo_montirgo.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';

/// Invoice (layar 18) untuk pesanan yang selesai dan lunas. Dibagikan sebagai
/// gambar; Stitch punya tombol Unduh PDF, tetapi dari menu Bagikan gambarnya
/// sudah bisa disimpan atau dicetak tanpa paket tambahan.
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key, required this.order});

  final Order order;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  final _kunciGambar = GlobalKey();
  bool _membagikan = false;
  String? _galat;

  Future<void> _bagikan() async {
    final bagikan = context.read<BagikanService>();
    final o = widget.order;
    setState(() {
      _membagikan = true;
      _galat = null;
    });
    try {
      final kertas =
          _kunciGambar.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final gambar = await kertas.toImage(pixelRatio: 3);
      final data = await gambar.toByteData(format: ui.ImageByteFormat.png);
      gambar.dispose();
      await bagikan.gambar(
        data!.buffer.asUint8List(),
        namaFile: '${o.nomorInvoice.replaceAll('/', '-')}.png',
        teks: 'Invoice MontirGo ${o.nomorInvoice}',
      );
    } catch (_) {
      _galat = 'Invoice belum bisa dibagikan. Coba lagi sebentar lagi.';
    } finally {
      if (mounted) setState(() => _membagikan = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Invoice')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.pageMargin),
      // Selalu tema terang: yang dibagikan sama dengan yang terlihat, dan
      // tetap terbaca bila dicetak.
      child: Theme(
        data: lightTheme,
        child: RepaintBoundary(
          key: _kunciGambar,
          child: _Kertas(
            order: widget.order,
            pelanggan: context.watch<AuthProvider>().profile?.fullName,
          ),
        ),
      ),
    ),
    bottomNavigationBar: BarBawah(
      galat: _galat,
      child: PrimaryButton(
        label: 'Bagikan Invoice',
        icon: AppIcons.shareNetwork,
        isLoading: _membagikan,
        loadingLabel: 'Menyiapkan…',
        onPressed: _bagikan,
      ),
    ),
  );
}

class _Kertas extends StatelessWidget {
  const _Kertas({required this.order, required this.pelanggan});

  final Order order;
  final String? pelanggan;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    final r = o.relasi;
    final waktu = (o.completedAt ?? o.createdAt).toLocal();
    final garis = Divider(height: AppSpace.lg, color: p.border);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: MerekMontirGo(gaya: text.headlineSmall)),
                const StatusChip(label: 'LUNAS', tone: ChipTone.success),
              ],
            ),
            Text(
              o.nomorInvoice,
              style: text.bodyMedium?.copyWith(fontFamily: kFontMono),
            ),
            Text(formatTanggalJam(waktu), style: text.bodySmall),
            garis,
            _Dua(
              _Info('Pelanggan', r.namaPelanggan ?? pelanggan ?? '-'),
              _Info(o.sebutanMitra, r.namaMitra ?? '-'),
            ),
            const SizedBox(height: AppSpace.sm),
            _Dua(
              _Info('Kendaraan', r.namaKendaraan ?? '-', mono: r.platNomor),
              _Info('Jenis Layanan', o.serviceType.label),
            ),
            garis,
            for (final (label, nilai) in o.rincianInvoice)
              _Baris(label, formatRupiah(nilai)),
            garis,
            _Baris('Total', formatRupiah(o.finalPrice ?? 0), tebal: true),
            if (o.adaPenyesuaian) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(
                'Harga akhir diisi ${o.derek ? 'mitra derek' : 'montir'} '
                'setelah pekerjaan selesai.',
                style: text.bodySmall,
              ),
            ],
            garis,
            _Baris('Metode bayar', switch (o.paymentMethod) {
              PaymentMethod.digital => 'Digital (simulasi)',
              final m => m?.label ?? '-',
            }),
            if (o.danaDitahan != null)
              _Baris('Dibayar di awal', formatRupiah(o.danaDitahan!)),
            if (o.kekuranganTerbayar > 0)
              _Baris(
                'Dibayar setelah selesai',
                formatRupiah(o.kekuranganTerbayar),
              ),
            if (o.danaKembali > 0)
              _Baris('Dikembalikan', formatRupiah(o.danaKembali)),
          ],
        ),
      ),
    );
  }
}

class _Dua extends StatelessWidget {
  const _Dua(this.kiri, this.kanan);

  final Widget kiri;
  final Widget kanan;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpace.sm,
    children: [
      Expanded(child: kiri),
      Expanded(child: kanan),
    ],
  );
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.nilai, {this.mono});

  final String label;
  final String nilai;

  /// Nomor polisi, ditulis dengan huruf lebar tetap di bawah [nilai].
  final String? mono;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall),
        Text(nilai, style: text.titleSmall),
        if (mono != null)
          Text(mono!, style: text.bodySmall?.copyWith(fontFamily: kFontMono)),
      ],
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai, {this.tebal = false});

  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gaya = tebal
        ? text.titleMedium?.copyWith(color: p.navy)
        : text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: gaya)),
          const SizedBox(width: AppSpace.sm),
          Text(
            nilai,
            style: gaya?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Membuka invoice dari Riwayat dan layar Pembayaran & Ulasan.
Future<void> bukaInvoice(BuildContext context, Order order) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => InvoiceScreen(order: order)));
