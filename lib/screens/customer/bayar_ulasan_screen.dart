import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/pesan_error.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/field_label.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/primary_button.dart';

/// Pembayaran & Ulasan (layar 6): foto bukti, harga final, metode bayar
/// (simulasi Tunai / Digital), dan rating. Tombol: "Bayar & Kirim Ulasan".
class BayarUlasanScreen extends StatefulWidget {
  const BayarUlasanScreen({super.key, required this.order});

  final Order order;

  @override
  State<BayarUlasanScreen> createState() => _BayarUlasanScreenState();
}

class _BayarUlasanScreenState extends State<BayarUlasanScreen> {
  late Order _order = widget.order;
  late final Future<String?> _urlBukti;
  PaymentMethod? _metode;
  int _rating = 0;
  final _komentar = TextEditingController();
  bool _mengirim = false;
  String? _galat;
  bool _selesai = false;

  @override
  void initState() {
    super.initState();
    final pesanan = context.read<OrderService>();
    final path = _order.proofPhotoPath;
    _urlBukti = path == null
        ? Future.value(null)
        : pesanan.urlFoto(path).then<String?>((u) => u).catchError((_) => null);
    // Pesanan dari layar Lacak belum membawa nama mitra & status ulasan.
    if (_order.relasi.namaMitra == null) {
      pesanan
          .ambil(_order.id)
          .then((o) {
            if (mounted) setState(() => _order = o);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _komentar.dispose();
    super.dispose();
  }

  bool get _perluBayar => !_order.sudahDibayar;
  bool get _perluUlasan => !_order.relasi.punyaUlasan;

  bool get _siap =>
      (!_perluBayar || _metode != null) && (!_perluUlasan || _rating > 0);

  Future<void> _kirim() async {
    final pesanan = context.read<OrderService>();
    final aktif = context.read<PesananAktifProvider>();
    setState(() {
      _mengirim = true;
      _galat = null;
    });
    try {
      if (_perluBayar) {
        _order = (await pesanan.bayar(
          _order.id,
          _metode!,
        )).lengkapiDari(_order);
      }
      if (_perluUlasan) {
        await pesanan.kirimUlasan(_order, _rating, _komentar.text);
        _order = _order.denganUlasan();
      }
      aktif.perbarui(_order);
      _selesai = true;
    } catch (e) {
      _galat = pesanError(e);
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selesai || (!_perluBayar && !_perluUlasan)) {
      return _Terimakasih(order: _order);
    }
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = _order;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran & Ulasan')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          Text('Pekerjaan selesai', style: text.headlineSmall),
          Text(
            '${o.judul}${o.relasi.namaMitra == null ? '' : ' • oleh ${o.relasi.namaMitra}'}',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const FieldLabel('Foto Bukti Pekerjaan'),
          FutureBuilder<String?>(
            future: _urlBukti,
            builder: (context, snap) {
              final url = snap.data;
              return Container(
                height: 180,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: p.border),
                ),
                child: url == null
                    ? Center(
                        child: snap.connectionState == ConnectionState.done
                            ? Text(
                                'Foto belum bisa dimuat.',
                                style: text.bodyMedium?.copyWith(
                                  color: p.textSecondary,
                                ),
                              )
                            : const CircularProgressIndicator(),
                      )
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(AppIcons.image, color: p.textSecondary),
                        ),
                      ),
              );
            },
          ),
          const FieldLabel('Rincian Biaya'),
          _Baris(
            label: 'Estimasi awal',
            nilai: formatRupiah(o.estimatedPrice ?? 0),
          ),
          const SizedBox(height: AppSpace.xxs),
          _Baris(
            label: 'Total',
            nilai: formatRupiah(o.finalPrice ?? 0),
            tebal: true,
          ),
          if (o.hargaJauhDariEstimasi) ...[
            const SizedBox(height: AppSpace.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, size: 18, color: p.textSecondary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(
                    'Harga final berbeda lebih dari 20% dari estimasi'
                    '${o.derek ? '' : ', biasanya karena suku cadang'}. '
                    'Tanyakan rinciannya ke '
                    '${o.derek ? 'mitra derek' : 'montir'} bila perlu.',
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          if (_perluBayar) ...[
            const FieldLabel('Metode Bayar'),
            _PilihanBayar(
              metode: PaymentMethod.cash,
              ikon: AppIcons.money,
              keterangan:
                  'Bayar langsung ke ${o.derek ? 'mitra derek' : 'montir'}.',
              dipilih: _metode == PaymentMethod.cash,
              onTap: () => setState(() => _metode = PaymentMethod.cash),
            ),
            const SizedBox(height: AppSpace.xs),
            _PilihanBayar(
              metode: PaymentMethod.digital,
              ikon: AppIcons.creditCard,
              keterangan: 'Simulasi pembayaran digital, tanpa uang sungguhan.',
              dipilih: _metode == PaymentMethod.digital,
              onTap: () => setState(() => _metode = PaymentMethod.digital),
            ),
          ],
          if (_perluUlasan) ...[
            const FieldLabel('Beri Rating'),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i bintang',
                    iconSize: 36,
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating ? AppIconsFill.star : AppIcons.star,
                      color: i <= _rating ? p.brand : p.textSecondary,
                    ),
                  ),
              ],
            ),
            Center(
              child: Text(switch (_rating) {
                0 => 'Ketuk bintang untuk menilai',
                1 => 'Sangat kurang',
                2 => 'Kurang',
                3 => 'Cukup',
                4 => 'Baik',
                _ => 'Sangat baik',
              }, style: text.bodyMedium?.copyWith(color: p.textSecondary)),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _komentar,
              minLines: 2,
              maxLines: 4,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText: 'Ceritakan pengalamanmu (opsional)',
              ),
            ),
          ],
          if (_galat != null) ...[
            const SizedBox(height: AppSpace.sm),
            ErrorBanner(pesan: _galat!),
          ],
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.border)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.sm,
          AppSpace.pageMargin,
          AppSpace.sm,
        ),
        child: SafeArea(
          top: false,
          child: PrimaryButton(
            label: _perluBayar ? 'Bayar & Kirim Ulasan' : 'Kirim Ulasan',
            isLoading: _mengirim,
            loadingLabel: 'Mengirim…',
            onPressed: _siap ? _kirim : null,
          ),
        ),
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris({required this.label, required this.nilai, this.tebal = false});

  final String label;
  final String nilai;
  final bool tebal;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final gaya = tebal
        ? text.titleMedium?.copyWith(color: p.navy)
        : text.bodyMedium?.copyWith(color: p.textSecondary);
    return Row(
      children: [
        Expanded(child: Text(label, style: gaya)),
        Text(
          nilai,
          textAlign: TextAlign.right,
          style: gaya?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PilihanBayar extends StatelessWidget {
  const _PilihanBayar({
    required this.metode,
    required this.ikon,
    required this.keterangan,
    required this.dipilih,
    required this.onTap,
  });

  final PaymentMethod metode;
  final IconData ikon;
  final String keterangan;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bentuk = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(color: dipilih ? p.brand : p.border),
    );
    return Material(
      color: dipilih ? p.brandTint : p.surface,
      shape: bentuk,
      child: InkWell(
        customBorder: bentuk,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(
            children: [
              Icon(ikon, color: dipilih ? p.brand : p.navy),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(metode.label, style: text.titleSmall),
                    Text(
                      keterangan,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                dipilih ? AppIconsFill.checkCircle : AppIcons.circle,
                color: dipilih ? p.brand : p.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Terimakasih extends StatelessWidget {
  const _Terimakasih({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              const Spacer(),
              const IconTile(icon: AppIconsFill.sealCheck),
              const SizedBox(height: AppSpace.lg),
              Text('Terima kasih!', style: text.headlineSmall),
              const SizedBox(height: AppSpace.xs),
              Text(
                'Pembayaran ${order.paymentMethod?.label ?? ''} '
                '${formatRupiah(order.finalPrice ?? 0)} tercatat dan '
                'ulasanmu membantu pelanggan lain.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Kembali ke Beranda',
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
