import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/teks_bayar.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../providers/lacak_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../services/order_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/dialog_batal.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/kartu_mitra.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/tahapan_status.dart';
import '../layar_pesanan.dart';
import 'pilih_cara_servis_screen.dart';

/// Pesanan Servis Berkala sebelum mitra berangkat: menunggu konfirmasi atau
/// sudah terjadwal. Begitu mitra berangkat, layar pindah ke Lacak Montir.
class PesananServisScreen extends StatelessWidget {
  const PesananServisScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LacakProvider(
        context.read<OrderService>(),
        context.read<PesananAktifProvider>().pemberitahu,
        order,
      ),
      child: const _Isi(),
    );
  }
}

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  late final Timer _cek;
  bool _pindah = false;
  late OrderStatus _statusTercatat;

  @override
  void initState() {
    super.initState();
    final lacak = context.read<LacakProvider>();
    _statusTercatat = lacak.order.status;
    unawaited(Future.microtask(lacak.batalkanBilaKedaluwarsa));
    _cek = Timer.periodic(
      const Duration(seconds: 10),
      (_) => lacak.batalkanBilaKedaluwarsa(),
    );
  }

  @override
  void dispose() {
    _cek.cancel();
    super.dispose();
  }

  /// Kartu Pesanan Aktif di Beranda ikut berubah walau Beranda tidak lagi
  /// menunggu layar ini ditutup (dibuka dari akhir alur booking).
  void _kabariBeranda(Order o) {
    if (o.status == _statusTercatat) return;
    _statusTercatat = o.status;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PesananAktifProvider>().muat();
    });
  }

  /// Mitra berangkat atau pekerjaan selesai → layar lain. Bila chat atau
  /// dialog sedang terbuka di atasnya, menunggu ditutup dulu.
  void _ikutiStatus(Order o) {
    final diDepan = ModalRoute.of(context)?.isCurrent ?? true;
    if (_pindah ||
        !diDepan ||
        o.menungguJadwal ||
        o.status == OrderStatus.cancelled) {
      return;
    }
    _pindah = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => layarPesanan(o)),
      );
    });
  }

  Future<void> _batalkan(LacakProvider lacak) async {
    final alasan = await tampilkanDialogBatal(
      context,
      isi:
          'Mitra yang kamu pilih akan diberi tahu. ${lacak.order.kalimatBatal} '
          'Pilih alasannya:',
      daftarAlasan: alasanBatalServis,
    );
    if (alasan != null) await lacak.batalkan(alasan);
  }

  @override
  Widget build(BuildContext context) {
    final lacak = context.watch<LacakProvider>();
    final o = lacak.order;
    _kabariBeranda(o);
    _ikutiStatus(o);
    if (o.status == OrderStatus.cancelled) return _Batal(order: o);

    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final menunggu = o.status == OrderStatus.searching;
    final batas = o.searchExpiresAt;
    final mitra = o.relasi.namaMitra ?? 'Mitra';

    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan Servis')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.xs,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        children: [
          Text(
            menunggu ? 'Menunggu konfirmasi' : 'Servis terjadwal',
            style: text.headlineSmall,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            menunggu
                ? '$mitra menjawab paling lambat'
                      '${batas == null ? ' dalam 2 jam' : ' pukul ${formatJam(batas)}'}. '
                      'Bila tidak ada jawaban, pesanan batal otomatis. '
                      '${o.kalimatBatal}'
                : '$mitra datang ke lokasimu sesuai jadwal. Posisinya bisa '
                      'dilacak setelah berangkat.',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.md),
          TahapanStatus(order: o),
          const SizedBox(height: AppSpace.md),
          // Nomor HP mitra baru berguna setelah ia menyanggupi.
          KartuMitraPesanan(order: o, denganTelepon: !menunggu),
          const SizedBox(height: AppSpace.sm),
          AppCard(
            child: Column(
              children: [
                if (o.scheduledAt != null)
                  _Info(
                    AppIcons.calendarCheck,
                    formatJadwal(o.scheduledAt!),
                    'Jadwal servis',
                  ),
                _Info(
                  AppIcons.toolbox,
                  o.judul,
                  [
                    o.namaKendaraan ?? o.jenisKendaraan?.label,
                    o.relasi.platNomor,
                  ].whereType<String>().join(' • '),
                ),
                _Info(
                  AppIcons.mapPin,
                  o.pickupAddress ?? 'Titik lokasimu di peta',
                  'Lokasi servis',
                ),
                _Info(
                  AppIcons.receipt,
                  'Estimasi ${formatRupiah(o.estimatedPrice ?? 0)}',
                  'Biaya akhir menyesuaikan suku cadang yang kamu setujui.',
                  terakhir: o.paymentMethod == null,
                ),
                if (o.paymentMethod != null)
                  _Info(
                    AppIcons.wallet,
                    o.paymentMethod!.label,
                    o.kalimatBayarBerjalan,
                    terakhir: true,
                  ),
              ],
            ),
          ),
          if (lacak.galat != null) ...[
            const SizedBox(height: AppSpace.sm),
            ErrorBanner(pesan: lacak.galat!),
          ],
          const SizedBox(height: AppSpace.md),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: p.danger),
            onPressed: lacak.memproses ? null : () => _batalkan(lacak),
            child: const Text('Batalkan Pesanan'),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.ikon, this.judul, this.isi, {this.terakhir = false});

  final IconData ikon;
  final String judul;
  final String isi;
  final bool terakhir;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: terakhir ? 0 : AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 22, color: p.navy),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  style: text.titleSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (isi.isNotEmpty) Text(isi, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pesanan servis batal. Ditolak / tidak dijawab mitra → ajakan memilih
/// mitra lain dengan isian yang sama.
class _Batal extends StatelessWidget {
  const _Batal({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mitra = order.relasi.namaMitra ?? 'Mitra';
    final (String judul, String isi) = switch (order.cancelReason) {
      CancelReason.partnerDeclined => (
        '$mitra tidak bisa mengerjakan',
        'Alasan: ${order.cancelNote ?? '-'}. ${order.kalimatBatal} '
            'Pilih mitra lain, isianmu masih tersimpan.',
      ),
      CancelReason.noPartner => (
        '$mitra belum menjawab',
        'Waktu 2 jam sudah habis, jadi pesanan batal otomatis. '
            '${order.kalimatBatal} Pilih mitra lain, isianmu masih tersimpan.',
      ),
      _ => ('Pesanan dibatalkan', order.kalimatBatal),
    };
    final bisaPilihLagi =
        order.cancelReason == CancelReason.partnerDeclined ||
        order.cancelReason == CancelReason.noPartner;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              const Spacer(),
              const IconTile(icon: AppIcons.xCircle, tone: IconTileTone.navy),
              const SizedBox(height: AppSpace.lg),
              Text(
                judul,
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                isi,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const Spacer(),
              if (bisaPilihLagi) ...[
                PrimaryButton(
                  label: 'Pilih Mitra Lain',
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => UlangiServisScreen(lama: order),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                TextButton(
                  onPressed: () {
                    context.read<PesananAktifProvider>().tutupKabar(order);
                    Navigator.of(context).pop();
                  },
                  child: const Text('Kembali ke Beranda'),
                ),
              ] else
                PrimaryButton(
                  label: 'Kembali ke Beranda',
                  onPressed: () => Navigator.of(context).pop(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
