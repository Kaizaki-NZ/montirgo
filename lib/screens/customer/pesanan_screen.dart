import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/format.dart';
import '../../core/invoice.dart';
import '../../core/theme.dart';
import '../../models/dealer.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../models/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/favorit_provider.dart';
import '../../providers/koneksi_provider.dart';
import '../../providers/lokasi_provider.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../providers/tiket_dealer_provider.dart';
import '../../services/dealer_service.dart';
import '../../services/order_service.dart';
import '../../widgets/chip_layanan.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/tombol_favorit.dart';
import 'darurat/darurat_form_screen.dart';
import 'dealer/kartu_tiket_dealer.dart';
import 'dealer/tiket_dealer_screen.dart';
import 'derek/pesan_derek_screen.dart';
import 'invoice_screen.dart';
import 'layar_pesanan.dart';
import 'servis/pilih_cara_servis_screen.dart';

/// Satu baris di tab Pesanan: pesanan ke mitra atau booking dealer.
class _Baris {
  _Baris.pesanan(Order this.order)
    : booking = null,
      waktu = order.createdAt,
      berlangsung = order.status.aktif || order.perluBayar;

  _Baris.dealer(BookingDealer this.booking)
    : order = null,
      waktu = booking.dibuat,
      berlangsung = booking.status.berjalan;

  final Order? order;
  final BookingDealer? booking;
  final DateTime waktu;

  /// Berjalan, atau sudah selesai tetapi belum lunas.
  final bool berlangsung;
}

/// Layar 16 Pesanan (Stitch 16): tab Berlangsung (pesanan berjalan dan yang
/// belum dibayar) dan Riwayat (selesai/dibatalkan), pesanan mitra dan booking
/// dealer dalam satu daftar. Setiap kartu memuat tag
/// jenis, status, kendaraan, tanggal, dan satu tombol aksi (ALUR.md 5).
class PesananScreen extends StatefulWidget {
  const PesananScreen({super.key});

  @override
  State<PesananScreen> createState() => _PesananScreenState();
}

class _PesananScreenState extends State<PesananScreen> with SaatPulih {
  late Future<List<_Baris>> _daftar;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _muat();
    // Microtask: muat() bisa memberi tahu pendengar, dan ini di tengah build.
    Future.microtask(context.read<FavoritProvider>().muat);
  }

  void _muat() {
    final id = context.read<AuthProvider>().profile!.id;
    _daftar = _gabung(
      context.read<OrderService>().daftarPelanggan(id),
      context.read<DealerService>().daftar(),
    );
  }

  /// Terbaru dulu, sama untuk kedua jenis.
  static Future<List<_Baris>> _gabung(
    Future<List<Order>> pesanan,
    Future<List<BookingDealer>> dealer,
  ) async {
    final (o, d) = await (pesanan, dealer).wait;
    return [...o.map(_Baris.pesanan), ...d.map(_Baris.dealer)]
      ..sort((a, b) => b.waktu.compareTo(a.waktu));
  }

  @override
  void saatPulih() => _segarkan();

  Future<void> _segarkan() async {
    setState(_muat);
    await _daftar.catchError((_) => <_Baris>[]);
  }

  Future<void> _buka(Order o) async {
    final aktif = context.read<PesananAktifProvider>();
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => layarPesanan(o)));
    if (!mounted) return;
    aktif.muat();
    await _segarkan();
  }

  Future<void> _bukaTiket(BookingDealer b) async {
    final tiket = context.read<TiketDealerProvider>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TiketDealerScreen(booking: b)),
    );
    if (!mounted) return;
    tiket.muat();
    await _segarkan();
  }

  Future<void> _pesanLagi(Order o) async {
    final aktif = context.read<PesananAktifProvider>();
    switch (o.serviceType) {
      case ServiceType.towing:
        break;
      case ServiceType.routine:
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => UlangiServisScreen(lama: o)));
        if (!mounted) return;
        aktif.muat();
        return _segarkan();
      case ServiceType.emergency:
        break;
    }
    final pesan = ScaffoldMessenger.of(context);
    if (aktif.penghalang != null) {
      pesan.showSnackBar(
        const SnackBar(
          content: Text(
            'Kamu masih punya pesanan yang berjalan. Selesaikan atau batalkan dulu.',
          ),
        ),
      );
      return;
    }
    final lokasi = context.read<LokasiProvider>();
    final posisi = lokasi.posisi;
    if (posisi == null) {
      pesan.showSnackBar(
        const SnackBar(
          content: Text('Tentukan lokasimu di Beranda dulu, lalu pesan lagi.'),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => o.derek
            ? PesanDerekScreen(lokasi: posisi, alamat: lokasi.alamat, lama: o)
            : DaruratFormScreen(lokasi: posisi, alamat: lokasi.alamat),
      ),
    );
    if (!mounted) return;
    aktif.muat();
    await _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.pageMargin,
              0,
              AppSpace.pageMargin,
              AppSpace.sm,
            ),
            child: _SaklarTab(
              pilihan: const ['Berlangsung', 'Riwayat'],
              aktif: _tab,
              onPilih: (i) => setState(() => _tab = i),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _segarkan,
        child: FutureBuilder<List<_Baris>>(
          future: _daftar,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                children: const [
                  ErrorBanner(
                    pesan:
                        'Pesanan belum bisa dimuat. Tarik ke bawah untuk '
                        'mencoba lagi.',
                  ),
                ],
              );
            }
            final semua = snap.data!;
            final daftar = semua
                .where((b) => b.berlangsung == (_tab == 0))
                .toList();

            if (daftar.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  SegeraHadir(
                    icon: AppIcons.receipt,
                    judul: _tab == 0
                        ? 'Tidak ada pesanan berjalan'
                        : 'Belum ada pesanan',
                    isi: 'Mogok? Tekan Darurat di Beranda.',
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.pageMargin,
                AppSpace.md,
                AppSpace.pageMargin,
                AppSpace.lg,
              ),
              itemCount: daftar.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final booking = daftar[i].booking;
                if (booking != null) {
                  return KartuTiketPesanan(
                    booking: booking,
                    onLihat: () => _bukaTiket(booking),
                  );
                }
                final o = daftar[i].order!;
                return _tab == 0
                    ? _KartuBerlangsung(order: o, onAksi: () => _buka(o))
                    : _KartuRiwayat(
                        order: o,
                        onUlasan: () => _buka(o),
                        onPesanLagi: () => _pesanLagi(o),
                      );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Saklar dua tab: wadah abu-abu, tab aktif putih (Stitch 16).
class _SaklarTab extends StatelessWidget {
  const _SaklarTab({
    required this.pilihan,
    required this.aktif,
    required this.onPilih,
  });

  final List<String> pilihan;
  final int aktif;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < pilihan.length; i++)
            Expanded(
              child: Semantics(
                selected: i == aktif,
                button: true,
                child: Material(
                  color: i == aktif ? p.surface : Colors.transparent,
                  elevation: i == aktif ? 1 : 0,
                  shadowColor: const Color(0x220F172A),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: InkWell(
                    onTap: () => onPilih(i),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      height: AppSpace.touchTarget,
                      child: Center(
                        child: Text(
                          pilihan[i],
                          style: text.labelLarge?.copyWith(
                            color: i == aktif ? p.navy : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Ban bocor • Honda Beat".
String _judulKartu(Order o) {
  final kendaraan = o.namaKendaraan ?? o.jenisKendaraan?.label;
  return [o.judul, ?kendaraan].join(' • ');
}

class _KartuBerlangsung extends StatelessWidget {
  const _KartuBerlangsung({required this.order, required this.onAksi});

  final Order order;
  final VoidCallback onAksi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    final perluBayar = o.perluBayar;
    final mencari = o.status == OrderStatus.searching;
    final jadwal = o.scheduledAt;
    final keterangan = o.menungguJadwal && jadwal != null
        ? '${formatJadwal(jadwal)}\n${o.relasi.namaMitra ?? 'Mitra'}'
        : perluBayar
        ? o.kekurangan > 0
              ? 'Kekurangan ${formatRupiah(o.kekurangan)}'
              : 'Total ${formatRupiah(o.finalPrice ?? o.estimatedPrice ?? 0)}'
        : mencari
        ? 'Mencari ${o.sebutanMitra.toLowerCase()} terdekat…'
        : '${o.sebutanMitra}: ${o.relasi.namaMitra ?? '-'}';

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.brand, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChipLayanan(o.serviceType),
              const Spacer(),
              StatusChip(
                label: !perluBayar
                    ? o.labelStatus
                    : o.kekurangan > 0
                    ? 'Kurang bayar'
                    : 'Belum dibayar',
                icon: o.jenisKendaraan == VehicleType.mobil
                    ? AppIcons.car
                    : AppIcons.motorcycle,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_judulKartu(o), style: text.titleMedium),
                    Text(
                      keterangan,
                      style: text.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              FilledButton(
                onPressed: onAksi,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, AppSpace.touchTarget),
                ),
                child: Text(
                  perluBayar
                      ? 'Bayar'
                      : mencari || o.menungguJadwal
                      ? 'Lihat'
                      : 'Lacak',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KartuRiwayat extends StatelessWidget {
  const _KartuRiwayat({
    required this.order,
    required this.onUlasan,
    required this.onPesanLagi,
  });

  final Order order;
  final VoidCallback onUlasan;
  final VoidCallback onPesanLagi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final o = order;
    final selesai = o.status == OrderStatus.completed;
    final perluUlasan = o.perluUlasan;
    final mitraId = o.partnerId;
    final namaMitra = o.relasi.namaMitra;
    final harga = selesai ? o.finalPrice : null;
    final tanggal = formatTanggal((o.completedAt ?? o.createdAt).toLocal());

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChipLayanan(o.serviceType),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                  tanggal,
                  style: text.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              StatusChip(
                label: o.labelStatus,
                tone: selesai ? ChipTone.success : ChipTone.danger,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(_judulKartu(o), style: text.titleMedium),
              ),
              if (harga != null)
                Text(
                  formatRupiah(harga),
                  style: text.titleMedium?.copyWith(
                    color: p.navy,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          Row(
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      namaMitra ?? (selesai ? '-' : 'Tidak jadi dikerjakan'),
                      style: text.bodySmall,
                    ),
                    if (selesai && o.paymentMethod != null || o.danaKembali > 0)
                      Text(
                        [
                          if (o.paymentMethod != null) o.paymentMethod!.label,
                          if (o.danaKembali > 0)
                            '${formatRupiah(o.danaKembali)} dikembalikan',
                        ].join(' • '),
                        style: text.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              if (selesai && mitraId != null && namaMitra != null)
                TombolFavorit(mitraId: mitraId, nama: namaMitra),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              if (perluUlasan) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: onUlasan,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                    ),
                    child: const Text('Beri Ulasan'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
              ] else if (o.punyaInvoice) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => bukaInvoice(context, o),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                    ),
                    child: const Text('Lihat Invoice'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: onPesanLagi,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                  ),
                  child: const Text('Pesan Lagi'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
