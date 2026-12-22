import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/teks_bayar.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../providers/pencarian_provider.dart';
import '../../../providers/pesanan_aktif_provider.dart';
import '../../../services/notification_service.dart';
import '../../../services/order_service.dart';
import '../derek/pesan_derek_screen.dart';
import '../lacak_montir_screen.dart';
import '../servis/pilih_cara_servis_screen.dart';
import '../../../widgets/dialog_batal.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/primary_button.dart';
import '../../../models/vehicle.dart';
import '../../../widgets/peta_osm.dart';

/// Layar 23 Mencari Montir (Stitch 23), sekaligus hasilnya: 24 Tidak
/// Ditemukan, Dibatalkan, atau Montir Ditemukan (lanjut ke Lacak Montir).
class MencariMontirScreen extends StatelessWidget {
  const MencariMontirScreen({super.key, required this.order, this.foto});

  final Order order;

  /// Foto kendala, disimpan untuk "Cari Lagi" (diunggah ulang ke pesanan baru).
  final Uint8List? foto;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // key: pesanan baru (Cari Lagi) = provider & hitung mundur baru.
      key: ValueKey(order.id),
      create: (context) => PencarianProvider(
        context.read<OrderService>(),
        order,
        notifikasi: context.read<NotificationService>(),
      ),
      child: _Isi(foto: foto),
    );
  }
}

class _Isi extends StatelessWidget {
  const _Isi({this.foto});

  final Uint8List? foto;

  @override
  Widget build(BuildContext context) {
    final cari = context.watch<PencarianProvider>();
    final order = cari.order;

    // Beri tahu Beranda (kartu Pesanan Aktif) setiap status berubah.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.read<PesananAktifProvider>().perbarui(order);
    });

    return switch (order.status) {
      OrderStatus.searching => _Mencari(cari: cari),
      OrderStatus.cancelled when order.cancelReason == CancelReason.noPartner =>
        _TidakDitemukan(order: order, foto: foto),
      OrderStatus.cancelled => _Dibatalkan(order: cari.order),
      _ => _Ditemukan(order: order),
    };
  }
}

/// Tombol kembali bulat 48dp berlatar putih, mengambang di atas konten.
class _TombolKembali extends StatelessWidget {
  const _TombolKembali();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return IconButton(
      tooltip: 'Kembali',
      onPressed: () => Navigator.of(context).maybePop(),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppSpace.touchTarget),
        backgroundColor: p.surface,
        foregroundColor: p.navy,
        side: BorderSide(color: p.border),
        elevation: 2,
        shadowColor: const Color(0x330F172A),
      ),
      icon: const Icon(AppIcons.arrowLeft, size: 22),
    );
  }
}

/// Peta di atas (berpusat di lokasi pesanan, dengan denyut radar) dan sheet
/// berisi tahapan pencarian, ringkasan pesanan, dan tombol batal.
class _Mencari extends StatefulWidget {
  const _Mencari({required this.cari});

  final PencarianProvider cari;

  @override
  State<_Mencari> createState() => _MencariState();
}

class _MencariState extends State<_Mencari> {
  final _peta = MapController();

  @override
  void dispose() {
    _peta.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cari = widget.cari;
    final order = cari.order;
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    final titik = LatLng(order.pickupLat, order.pickupLng);
    final tinggiPeta = MediaQuery.sizeOf(context).height * 0.42;

    // Dibulatkan ke atas: tampil 0:00 hanya saat waktu benar-benar habis.
    final totalDetik = (cari.sisa.inMilliseconds / 1000).ceil();
    final sisa =
        '${totalDetik ~/ 60}:${(totalDetik % 60).toString().padLeft(2, '0')}';

    final jenis = order.jenisKendaraan;
    final mitra = order.sebutanMitra.toLowerCase();

    return Scaffold(
      // SizedBox.expand: Stack memenuhi layar supaya sheet sampai ke bawah.
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: tinggiPeta,
              child: PetaOsm(
                controller: _peta,
                pusatAwal: titik,
                zoomAwal: 15,
                penanda: [
                  Marker(
                    point: titik,
                    width: 160,
                    height: 160,
                    child: const _Denyut(),
                  ),
                ],
                tampilkanAtribusi: false,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.pageMargin),
                child: Row(
                  children: [
                    const _TombolKembali(),
                    const Spacer(),
                    _ChipWaktu(sisa: sisa),
                  ],
                ),
              ),
            ),
            Positioned(
              left: AppSpace.xs,
              top: tinggiPeta - 24 - AppSpace.xs - 20,
              child: const AtribusiOsm(),
            ),
            Positioned.fill(
              top: tinggiPeta - 24,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.xl),
                  ),
                  border: Border(top: BorderSide(color: p.border)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1A0F172A), blurRadius: 24),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.pageMargin,
                      AppSpace.xs,
                      AppSpace.pageMargin,
                      AppSpace.lg,
                    ),
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.symmetric(
                            vertical: AppSpace.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: p.textSecondary.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        'Mencari $mitra terdekat…',
                        style: text.headlineSmall,
                      ),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        'Kami cari sampai 3 menit. ${order.kalimatBayarBerjalan}',
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      _Tahapan(mitra: mitra),
                      const SizedBox(height: AppSpace.md),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
                          vertical: AppSpace.sm,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: p.brandTint,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              child: Icon(
                                jenis == VehicleType.mobil
                                    ? AppIcons.car
                                    : AppIcons.motorcycle,
                                size: 20,
                                color: p.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpace.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.judulLengkap,
                                    style: text.titleSmall,
                                  ),
                                  if (order.estimatedPrice != null)
                                    Text(
                                      'Estimasi ${formatRupiah(order.estimatedPrice!)}',
                                      style: text.labelMedium?.copyWith(
                                        color: p.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (cari.galat != null) ...[
                        const SizedBox(height: AppSpace.sm),
                        ErrorBanner(pesan: cari.galat!),
                      ],
                      const SizedBox(height: AppSpace.lg),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppSpace.buttonHeight,
                          ),
                        ),
                        onPressed: cari.membatalkan
                            ? null
                            : () => _konfirmasiBatal(context, cari),
                        child: Text(
                          cari.membatalkan
                              ? 'Membatalkan…'
                              : 'Batalkan Pencarian',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sisa waktu pencarian dalam pil putih di kanan atas peta.
class _ChipWaktu extends StatelessWidget {
  const _ChipWaktu({required this.sisa});

  final String sisa;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: 'Sisa waktu pencarian $sisa',
      excludeSemantics: true,
      child: Container(
        height: AppSpace.touchTarget,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppSpace.touchTarget / 2),
          border: Border.all(color: p.border),
          boxShadow: const [BoxShadow(color: Color(0x220F172A), blurRadius: 6)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.timer, size: 18, color: p.primary),
            const SizedBox(width: AppSpace.xxs),
            Text(
              sisa,
              style: text.labelMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tiga tahap pencarian: dibuat (selesai), ditawarkan (berjalan),
/// menunggu montir menerima (belum).
class _Tahapan extends StatelessWidget {
  const _Tahapan({required this.mitra});

  /// "montir" atau "derek".
  final String mitra;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;

    Widget langkah({
      required IconData ikon,
      required Color latar,
      required Color warna,
      required String teks,
      required TextStyle? gaya,
      Color? garis,
    }) {
      return Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: latar,
              shape: BoxShape.circle,
              border: garis == null ? null : Border.all(color: garis),
            ),
            child: Icon(ikon, size: 16, color: warna),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(teks, style: gaya)),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          langkah(
            ikon: AppIcons.check,
            latar: p.successTint,
            warna: p.success,
            teks: 'Pesanan dibuat',
            gaya: text.titleSmall,
          ),
          const SizedBox(height: AppSpace.sm),
          langkah(
            ikon: AppIcons.arrowsClockwise,
            latar: p.brandTint,
            warna: p.primary,
            teks: 'Menawarkan ke $mitra di sekitarmu',
            gaya: text.titleSmall?.copyWith(color: p.primary),
          ),
          const SizedBox(height: AppSpace.sm),
          langkah(
            ikon: AppIcons.hourglassSimple,
            latar: p.surface,
            warna: p.textSecondary,
            garis: p.border,
            teks: 'Menunggu $mitra menerima',
            gaya: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Denyut radar biru di titik lokasi pesanan.
class _Denyut extends StatefulWidget {
  const _Denyut();

  @override
  State<_Denyut> createState() => _DenyutState();
}

class _DenyutState extends State<_Denyut> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 32 + 128 * _c.value,
            height: 32 + 128 * _c.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.mapBlue.withValues(alpha: 0.22 * (1 - _c.value)),
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.mapBlue.withValues(alpha: 0.2),
            ),
          ),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.mapBlue,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Layar 25 Konfirmasi Batal: alasan wajib dipilih.
Future<void> _konfirmasiBatal(
  BuildContext context,
  PencarianProvider cari,
) async {
  final mitra = cari.order.sebutanMitra.toLowerCase();
  final alasan = await tampilkanDialogBatal(
    context,
    isi:
        'Pencarian $mitra dihentikan. ${cari.order.kalimatBatal} Pilih '
        'alasannya:',
  );
  if (alasan == null) return;
  await cari.batalkan(alasan);
}

/// Kerangka layar hasil: tombol kembali, ilustrasi, judul, penjelasan, lalu
/// tombol-tombol di bawah.
class _Hasil extends StatelessWidget {
  const _Hasil({
    required this.ilustrasi,
    required this.judul,
    required this.isi,
    required this.tombol,
  });

  final Widget ilustrasi;
  final String judul;
  final String isi;
  final List<Widget> tombol;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: _TombolKembali(),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ilustrasi,
                        const SizedBox(height: AppSpace.lg),
                        Text(
                          judul,
                          style: text.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpace.xs),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(
                            isi,
                            style: text.bodyMedium?.copyWith(
                              color: p.textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ...tombol,
            ],
          ),
        ),
      ),
    );
  }
}

/// Ilustrasi sederhana: kartu abu-abu dengan ikon besar di tengah.
class _Ilustrasi extends StatelessWidget {
  const _Ilustrasi({required this.ikon, required this.nada});

  final IconData ikon;
  final IconTileTone nada;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: 280,
      height: 180,
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      alignment: Alignment.center,
      child: IconTile(icon: ikon, tone: nada),
    );
  }
}

/// Layar 24: tidak ada mitra menerima dalam 3 menit. Tidak ada "Perluas
/// Radius"; tawarkan jalan keluar lain.
class _TidakDitemukan extends StatefulWidget {
  const _TidakDitemukan({required this.order, this.foto});

  final Order order;
  final Uint8List? foto;

  @override
  State<_TidakDitemukan> createState() => _TidakDitemukanState();
}

class _TidakDitemukanState extends State<_TidakDitemukan> {
  bool _mengirim = false;

  Future<void> _cariLagi() async {
    setState(() => _mengirim = true);
    try {
      final hasil = await context.read<OrderService>().pesanUlang(
        widget.order,
        foto: widget.foto,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              MencariMontirScreen(order: hasil.order, foto: widget.foto),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _mengirim = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(pesanError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final derek = widget.order.derek;
    final mitra = widget.order.sebutanMitra.toLowerCase();
    return _Hasil(
      ilustrasi: const _Ilustrasi(
        ikon: AppIcons.hourglassMedium,
        nada: IconTileTone.navy,
      ),
      judul: 'Belum ada $mitra yang tersedia',
      isi:
          'Semua $mitra di sekitarmu sedang sibuk, jadi pesananmu dibatalkan '
          'otomatis. ${widget.order.kalimatBatal}',
      tombol: [
        Text(
          'Yang bisa kamu lakukan',
          style: text.labelMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xs),
        PrimaryButton(
          label: 'Cari Lagi',
          loadingLabel: 'Mencari…',
          isLoading: _mengirim,
          onPressed: _mengirim ? null : _cariLagi,
        ),
        if (!derek) ...[
          const SizedBox(height: AppSpace.xs),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.buttonHeight),
            ),
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => PesanDerekScreen(
                  lokasi: widget.order.titikJemput,
                  alamat: widget.order.pickupAddress,
                  lama: widget.order,
                ),
              ),
            ),
            icon: const Icon(AppIcons.truck),
            label: const Text('Pesan Derek'),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Kendaraan diantar ke bengkel atau rumah pilihanmu',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
        TextButton(
          onPressed: derek
              ? () => Navigator.of(context).pop()
              : () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => PilihCaraServisScreen(
                      lokasi: widget.order.titikJemput,
                      alamat: widget.order.pickupAddress,
                    ),
                  ),
                ),
          child: Text(
            derek
                ? 'Kembali ke Beranda'
                : 'Jadwalkan Servis Berkala untuk nanti',
          ),
        ),
      ],
    );
  }
}

class _Dibatalkan extends StatelessWidget {
  const _Dibatalkan({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return _Hasil(
      ilustrasi: const _Ilustrasi(
        ikon: AppIcons.xCircle,
        nada: IconTileTone.navy,
      ),
      judul: 'Pesanan dibatalkan',
      isi:
          '${order.kalimatBatal} Butuh bantuan lagi? Pesan dari Beranda '
          'kapan saja.',
      tombol: [
        PrimaryButton(
          label: 'Kembali ke Beranda',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _Ditemukan extends StatelessWidget {
  const _Ditemukan({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return _Hasil(
      ilustrasi: const _Ilustrasi(
        ikon: AppIconsFill.sealCheck,
        nada: IconTileTone.brand,
      ),
      judul: '${order.sebutanMitra} ditemukan!',
      isi:
          '${order.sebutanMitra} sedang bersiap menuju lokasimu. '
          '${order.kalimatBayarBerjalan}',
      tombol: [
        PrimaryButton(
          label: 'Lacak ${order.sebutanMitra}',
          icon: AppIcons.mapTrifold,
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => LacakMontirScreen(order: order)),
          ),
        ),
      ],
    );
  }
}
