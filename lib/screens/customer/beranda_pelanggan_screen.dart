import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/theme.dart';
import '../../models/dealer.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../models/vehicle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/garasi_provider.dart';
import '../../providers/koneksi_provider.dart';
import '../../providers/lokasi_provider.dart';
import '../../providers/pesanan_aktif_provider.dart';
import '../../providers/tiket_dealer_provider.dart';
import '../../services/order_service.dart';
import '../../widgets/peta_osm.dart';
import '../../widgets/segera_hadir.dart';
import '../../widgets/status_chip.dart';
import '../shared/izin_lokasi_screen.dart';
import 'darurat/darurat_form_screen.dart';
import 'dealer/kartu_tiket_dealer.dart';
import 'dealer/tiket_dealer_screen.dart';
import 'derek/pesan_derek_screen.dart';
import 'garasi/baris_pengingat.dart';
import 'garasi/pengingat_servis_screen.dart';
import 'garasi/tambah_kendaraan_screen.dart';
import 'layar_pesanan.dart';
import 'pilih_lokasi_screen.dart';
import 'servis/pilih_cara_servis_screen.dart';

/// Layar 3 Beranda pelanggan (Stitch 3): peta lokasi dengan kartu sapaan
/// mengambang, lalu sheet yang bisa ditarik berisi Pesanan Aktif, tiga pintu
/// layanan, Kendaraan Saya, dan Riwayat Terakhir (ALUR.md 1).
class BerandaPelangganScreen extends StatefulWidget {
  const BerandaPelangganScreen({super.key, this.onBukaGarasi});

  /// Pindah ke tab Garasi (diisi CustomerShell).
  final VoidCallback? onBukaGarasi;

  @override
  State<BerandaPelangganScreen> createState() => _BerandaPelangganScreenState();
}

class _BerandaPelangganScreenState extends State<BerandaPelangganScreen>
    with SaatPulih {
  final _peta = MapController();
  LatLng? _posisiDiPeta;
  LatLng? _mitraDemoDipindahKe;
  late Future<Order?> _riwayat;

  @override
  void initState() {
    super.initState();
    final lokasi = context.read<LokasiProvider>();
    if (lokasi.status == StatusLokasi.memeriksa) lokasi.mulai();
    context.read<PesananAktifProvider>().muat();
    context.read<TiketDealerProvider>().muat();
    _ambilRingkasan();
  }

  /// Riwayat terakhir. Gagal dimuat cukup dianggap kosong: bagian ini
  /// pelengkap, bukan inti Beranda. Kendaraan datang dari GarasiProvider.
  void _ambilRingkasan() {
    _riwayat = context.read<OrderService>().riwayatTerakhir().catchError(
      (_) => null,
    );
  }

  @override
  void saatPulih() => _segarkan();

  /// Dipanggil setelah kembali dari layar lain (pesanan bisa berubah).
  void _segarkan() {
    if (!mounted) return;
    context.read<PesananAktifProvider>().muat();
    context.read<TiketDealerProvider>().muat();
    context.read<GarasiProvider>().muat();
    setState(_ambilRingkasan);
  }

  @override
  void dispose() {
    _peta.dispose();
    super.dispose();
  }

  /// Pindahkan kamera saat posisi baru didapat, dan (akun demo) pindahkan
  /// mitra contoh ke sekitar pengguna supaya demo bisa di mana saja.
  void _ikutiPosisi(LatLng? posisi) {
    if (posisi == null || posisi == _posisiDiPeta) return;
    _posisiDiPeta = posisi;
    // Setelah frame ini, saat peta sudah terpasang ke controller.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keTitik(posisi);
    });
    _pindahkanMitraDemo(posisi);
  }

  /// Pusatkan peta ke [titik] di bagian peta yang tidak tertutup kartu
  /// sapaan (atas) dan sheet (awalnya 60% bawah layar).
  void _keTitik(LatLng titik) {
    final tinggi = MediaQuery.sizeOf(context).height;
    _peta.move(titik, 16, offset: Offset(0, -tinggi * 0.26));
  }

  void _pindahkanMitraDemo(LatLng posisi) {
    final profil = context.read<AuthProvider>().profile;
    if (!kShowDemoTools || profil == null || !profil.isDemo) return;
    final terakhir = _mitraDemoDipindahKe;
    if (terakhir != null &&
        haversineKm(
              terakhir.latitude,
              terakhir.longitude,
              posisi.latitude,
              posisi.longitude,
            ) <
            1) {
      return;
    }
    _mitraDemoDipindahKe = posisi;
    context
        .read<OrderService>()
        .pindahkanMitraDemo(posisi)
        .catchError((_) => 0);
  }

  Future<void> _pilihDiPeta() async {
    final lokasi = context.read<LokasiProvider>();
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(builder: (_) => PilihLokasiScreen(awal: lokasi.posisi)),
    );
    if (hasil != null) {
      await lokasi.pilihManual(hasil.titik, alamat: hasil.alamat);
    }
  }

  Future<void> _bukaPesanan(Order order) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => layarPesanan(order)));
    _segarkan();
  }

  Future<void> _bukaTiket(BookingDealer booking) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TiketDealerScreen(booking: booking),
      ),
    );
    _segarkan();
  }

  Future<void> _bukaPengingat(Vehicle kendaraan) async {
    await PengingatServisScreen.buka(context, kendaraan);
    _segarkan();
  }

  /// Lokasi untuk memesan; bila belum ada, pengguna diajak memilih di peta.
  LatLng? _lokasiUntukPesan() {
    final posisi = context.read<LokasiProvider>().posisi;
    if (posisi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tentukan lokasimu dulu supaya montir tahu harus ke mana.',
          ),
        ),
      );
      _pilihDiPeta();
    }
    return posisi;
  }

  Future<void> _servisBerkala() async {
    final posisi = _lokasiUntukPesan();
    if (posisi == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PilihCaraServisScreen(
          lokasi: posisi,
          alamat: context.read<LokasiProvider>().alamat,
        ),
      ),
    );
    _segarkan();
  }

  Future<void> _darurat() => _pesanSekarang(
    (posisi, alamat) => DaruratFormScreen(lokasi: posisi, alamat: alamat),
  );

  Future<void> _derek() => _pesanSekarang(
    (posisi, alamat) => PesanDerekScreen(lokasi: posisi, alamat: alamat),
  );

  /// Darurat & Derek ditangani saat ini juga, jadi hanya satu dalam satu waktu.
  Future<void> _pesanSekarang(
    Widget Function(LatLng posisi, String? alamat) form,
  ) async {
    final aktif = context.read<PesananAktifProvider>().penghalang;
    if (aktif != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kamu masih punya pesanan yang berjalan. Selesaikan atau batalkan dulu.',
          ),
        ),
      );
      return _bukaPesanan(aktif);
    }
    final posisi = _lokasiUntukPesan();
    if (posisi == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => form(posisi, context.read<LokasiProvider>().alamat),
      ),
    );
    _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    final lokasi = context.watch<LokasiProvider>();

    switch (lokasi.status) {
      case StatusLokasi.memeriksa:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case StatusLokasi.perluIzin:
        return Scaffold(
          body: IzinLokasiScreen(
            izinAwal: lokasi.izin,
            lokasi: lokasi.layanan,
            onDiizinkan: lokasi.izinDiberikan,
            onPilihManual: _pilihDiPeta,
          ),
        );
      case StatusLokasi.mencari:
      case StatusLokasi.gagal:
      case StatusLokasi.ada:
        break;
    }

    _ikutiPosisi(lokasi.posisi);
    final posisi = lokasi.posisi;
    final p = AppPalette.of(context);

    return Scaffold(
      body: Stack(
        children: [
          PetaOsm(
            controller: _peta,
            pusatAwal: posisi ?? kTengahIndonesia,
            zoomAwal: posisi == null ? 4.5 : 16,
            penanda: [if (posisi != null) penandaSaya(context, posisi)],
            label: 'Peta lokasimu',
            // Atribusi dipasang sendiri di bawah kartu sapaan.
            tampilkanAtribusi: false,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _KartuSapaan(onUbahLokasi: _pilihDiPeta),
                  const SizedBox(height: AppSpace.xs),
                  if (lokasi.status == StatusLokasi.mencari) ...[
                    const _BannerPeta(
                      ikon: AppIcons.crosshair,
                      teks: 'Mencari lokasimu…',
                    ),
                    const SizedBox(height: AppSpace.xs),
                  ],
                  if (lokasi.status == StatusLokasi.gagal) ...[
                    _BannerPeta(
                      ikon: AppIcons.warningCircle,
                      teks: 'Lokasi belum ditemukan. Pastikan GPS menyala, atau pilih di peta.',
                      aksi: 'Pilih di Peta',
                      onAksi: _pilihDiPeta,
                    ),
                    const SizedBox(height: AppSpace.xs),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Flexible(child: AtribusiOsm()),
                      FloatingActionButton.small(
                        heroTag: 'lokasiku-beranda',
                        tooltip: 'Ke lokasiku',
                        backgroundColor: p.surface,
                        onPressed: () async {
                          await lokasi.perbaruiGps();
                          final baru = lokasi.posisi;
                          if (baru != null && mounted) _keTitik(baru);
                        },
                        child: Icon(AppIcons.crosshair, color: p.navy),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.6,
            minChildSize: 0.3,
            maxChildSize: 0.92,
            snap: true,
            snapSizes: const [0.3, 0.6, 0.92],
            builder: (context, gulir) => _IsiSheet(
              gulir: gulir,
              riwayat: _riwayat,
              onBukaGarasi: widget.onBukaGarasi,
              onDarurat: _darurat,
              onServis: _servisBerkala,
              onDerek: _derek,
              onBukaPesanan: _bukaPesanan,
              onBukaTiket: _bukaTiket,
              onBukaPengingat: _bukaPengingat,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu putih mengambang di atas peta: sapaan, alamat (ketuk untuk
/// mengubah lokasi), dan tombol notifikasi.
class _KartuSapaan extends StatelessWidget {
  const _KartuSapaan({required this.onUbahLokasi});

  final VoidCallback onUbahLokasi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final profil = context.watch<AuthProvider>().profile;
    final lokasi = context.watch<LokasiProvider>();
    final alamat = lokasi.posisi == null
        ? 'Lokasi belum ditentukan'
        : lokasi.alamat ??
              (lokasi.dipilihManual
                  ? 'Titik dipilih di peta'
                  : 'Lokasi GPS saat ini');

    return Material(
      color: p.surface,
      elevation: 3,
      shadowColor: const Color(0x330F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.sm,
          AppSpace.sm,
          AppSpace.xxs, // tombol lokasi sudah punya ruang sentuh sendiri
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Halo, ${profil?.firstName ?? ''}',
                    style: text.headlineSmall,
                  ),
                  Semantics(
                    button: true,
                    label: 'Ubah lokasi',
                    child: InkWell(
                      onTap: onUbahLokasi,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpace.touchTarget,
                        ),
                        child: Row(
                          children: [
                            Icon(AppIconsFill.mapPin, size: 16, color: p.brand),
                            const SizedBox(width: AppSpace.xxs),
                            Flexible(
                              child: Text(
                                alamat,
                                style: text.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpace.xxs),
                            Icon(
                              AppIcons.caretDown,
                              size: 14,
                              color: p.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            _TombolBulat(
              ikon: AppIcons.bell,
              tooltip: 'Notifikasi',
              onPressed: () => tampilkanSegeraHadir(context, 'Notifikasi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tombol ikon bulat 48dp dengan garis tepi (DESIGN.md: button-icon).
class _TombolBulat extends StatelessWidget {
  const _TombolBulat({
    required this.ikon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData ikon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppSpace.touchTarget),
        backgroundColor: p.background,
        foregroundColor: p.navy,
        side: BorderSide(color: p.border),
      ),
      icon: Icon(ikon, size: 22),
    );
  }
}

class _BannerPeta extends StatelessWidget {
  const _BannerPeta({
    required this.ikon,
    required this.teks,
    this.aksi,
    this.onAksi,
  });

  final IconData ikon;
  final String teks;
  final String? aksi;
  final VoidCallback? onAksi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: p.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.sm,
          AppSpace.xs,
          AppSpace.xs,
          AppSpace.xs,
        ),
        child: Row(
          children: [
            Icon(ikon, color: p.textSecondary, size: 20),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(teks, style: text.bodySmall)),
            if (aksi != null) TextButton(onPressed: onAksi, child: Text(aksi!)),
          ],
        ),
      ),
    );
  }
}

class _IsiSheet extends StatelessWidget {
  const _IsiSheet({
    required this.gulir,
    required this.riwayat,
    required this.onBukaGarasi,
    required this.onDarurat,
    required this.onServis,
    required this.onDerek,
    required this.onBukaPesanan,
    required this.onBukaTiket,
    required this.onBukaPengingat,
  });

  final ScrollController gulir;
  final Future<Order?> riwayat;
  final VoidCallback? onBukaGarasi;
  final VoidCallback onDarurat;
  final VoidCallback onServis;
  final VoidCallback onDerek;
  final void Function(Order) onBukaPesanan;
  final void Function(BookingDealer) onBukaTiket;
  final void Function(Vehicle) onBukaPengingat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final aktif = context.watch<PesananAktifProvider>().order;
    final tiket = context.watch<TiketDealerProvider>().berjalan.firstOrNull;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
        border: Border(top: BorderSide(color: p.border)),
        boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 24)],
      ),
      child: ListView(
        controller: gulir,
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
              margin: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
              decoration: BoxDecoration(
                color: p.textSecondary.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          if (aktif != null) ...[
            _KartuPesananAktif(
              order: aktif,
              onLihat: () => onBukaPesanan(aktif),
            ),
            SizedBox(height: tiket == null ? AppSpace.md : AppSpace.xs),
          ],
          if (tiket != null) ...[
            KartuTiketBeranda(booking: tiket, onLihat: () => onBukaTiket(tiket)),
            const SizedBox(height: AppSpace.md),
          ],
          Text('Butuh apa?', style: text.titleLarge),
          const SizedBox(height: AppSpace.xs),
          _UbinDarurat(onTap: onDarurat),
          const SizedBox(height: AppSpace.xs),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _UbinLayanan(
                    ikon: AppIcons.calendarCheck,
                    latarIkon: p.brandTint,
                    warnaIkon: p.primary,
                    judul: 'Servis Berkala',
                    isi: 'Montir atau dealer resmi',
                    onTap: onServis,
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: _UbinLayanan(
                    ikon: AppIcons.truck,
                    latarIkon: p.navyTint,
                    warnaIkon: p.navy,
                    judul: 'Derek',
                    isi: 'Angkut kendaraan',
                    onTap: onDerek,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(child: Text('Kendaraan Saya', style: text.titleLarge)),
              TextButton(onPressed: onBukaGarasi, child: const Text('Garasi')),
            ],
          ),
          Builder(
            builder: (context) {
              final garasi = context.watch<GarasiProvider>();
              if (!garasi.sudahDimuat && garasi.memuat) {
                return const SizedBox(height: 72);
              }
              return _KartuKendaraan(
                utama: garasi.utama,
                onBukaPengingat: onBukaPengingat,
              );
            },
          ),
          const SizedBox(height: AppSpace.md),
          Text('Riwayat Terakhir', style: text.titleLarge),
          const SizedBox(height: AppSpace.xs),
          FutureBuilder<Order?>(
            future: riwayat,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(height: 72);
              }
              final order = snap.data;
              if (order == null) {
                return Text(
                  'Belum ada riwayat. Pesanan yang selesai akan muncul di sini.',
                  style: text.bodyMedium?.copyWith(color: p.textSecondary),
                );
              }
              return _KartuRiwayat(order: order);
            },
          ),
        ],
      ),
    );
  }
}

/// Latar kartu bergaris tepi yang dipakai ubin & kartu di sheet.
BoxDecoration _kotak(AppPalette p, {Color? latar, Color? garis}) =>
    BoxDecoration(
      color: latar ?? p.background,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: garis ?? p.border),
    );

/// Kotak ikon persegi membulat (40dp) dengan latar tint.
class _KotakIkon extends StatelessWidget {
  const _KotakIkon({
    required this.ikon,
    required this.latar,
    required this.warna,
    this.bulat = false,
    this.ukuran = 40,
    this.ukuranIkon = 22,
  });

  final IconData ikon;
  final Color latar;
  final Color warna;
  final bool bulat;
  final double ukuran;
  final double ukuranIkon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ukuran,
      height: ukuran,
      decoration: BoxDecoration(
        color: latar,
        shape: bulat ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: bulat ? null : BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(ikon, size: ukuranIkon, color: warna),
    );
  }
}

class _KartuPesananAktif extends StatelessWidget {
  const _KartuPesananAktif({required this.order, required this.onLihat});

  final Order order;
  final VoidCallback onLihat;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    final mencari = order.status == OrderStatus.searching;
    final selesai = order.status == OrderStatus.completed;
    final perluBayar = order.perluBayar;
    final ditolak = order.status == OrderStatus.cancelled;
    final jadwal = order.scheduledAt;
    final judul = ditolak
        ? order.cancelReason == CancelReason.noPartner
              ? 'Perlu tindakan: mitra belum menjawab'
              : 'Perlu tindakan: mitra tidak bisa'
        : mencari && !order.menungguJadwal
        ? 'Mencari ${order.sebutanMitra.toLowerCase()}…'
        : perluBayar
        ? order.kekurangan > 0
              ? 'Selesai, ada kekurangan'
              : 'Selesai, belum dibayar'
        : selesai
        ? 'Selesai, beri ulasan'
        : order.menungguJawabanHarga
        ? '${order.sebutanMitra} mengajukan harga baru'
        : order.menungguJawabanDerek
        ? 'Montir menyarankan derek'
        : order.derekDisetujui
        ? 'Kamu setuju diderek'
        : order.labelStatus;
    final rincian = [
      order.judul,
      if ((order.menungguJadwal || ditolak) && jadwal != null)
        formatJadwal(jadwal)
      else if (order.kekurangan > 0)
        'Kurang ${formatRupiah(order.kekurangan)}'
      else if (selesai && order.finalPrice != null)
        formatRupiah(order.finalPrice!)
      else if (order.menungguJawabanHarga)
        'Menunggu jawabanmu: ${formatRupiah(order.ajuanHarga!.harga)}'
      else if (order.estimatedPrice != null)
        'Estimasi ${formatRupiah(order.estimatedPrice!)}',
    ].join(' • ');

    return Semantics(
      container: true,
      label: ditolak ? 'Pesanan yang perlu tindakan' : 'Pesanan aktif',
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: _kotak(p, latar: p.brandTint, garis: p.brandBorder),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Wrap: label & judul turun ke baris baru bila layar sempit.
                  Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusChip(
                        label: order.serviceType.label,
                        tone: order.serviceType == ServiceType.emergency
                            ? ChipTone.danger
                            : ChipTone.navy,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            order.jenisKendaraan == VehicleType.mobil
                                ? AppIcons.car
                                : AppIcons.motorcycle,
                            size: 16,
                            color: p.brand,
                          ),
                          const SizedBox(width: AppSpace.xxs),
                          Flexible(child: Text(judul, style: text.titleSmall)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Text(rincian, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            FilledButton(
              onPressed: onLihat,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, AppSpace.touchTarget),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                textStyle: text.labelMedium,
              ),
              child: Text(
                mencari ||
                        ditolak ||
                        order.menungguJadwal ||
                        order.menungguJawabanDerek ||
                        order.menungguJawabanHarga ||
                        (order.derekDisetujui && !selesai)
                    ? 'Lihat'
                    : perluBayar
                    ? 'Bayar'
                    : selesai
                    ? 'Nilai'
                    : 'Lacak',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pintu Darurat: blok merah selebar layar (DESIGN.md: Emergency Tile).
class _UbinDarurat extends StatelessWidget {
  const _UbinDarurat({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: p.danger,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(
            children: [
              _KotakIkon(
                ikon: AppIconsFill.siren,
                latar: Colors.white.withValues(alpha: 0.15),
                warna: Colors.white,
                ukuran: 48,
                ukuranIkon: 28,
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Darurat',
                      style: text.headlineSmall?.copyWith(color: Colors.white),
                    ),
                    Text(
                      'Montir datang dalam ±15 menit',
                      style: text.bodySmall?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Icon(AppIcons.arrowRight, color: Colors.white, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pintu Servis Berkala / Derek: ubin putih setengah lebar.
class _UbinLayanan extends StatelessWidget {
  const _UbinLayanan({
    required this.ikon,
    required this.latarIkon,
    required this.warnaIkon,
    required this.judul,
    required this.isi,
    required this.onTap,
  });

  final IconData ikon;
  final Color latarIkon;
  final Color warnaIkon;
  final String judul;
  final String isi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    return Material(
      color: p.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: p.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _KotakIkon(
                ikon: ikon,
                latar: latarIkon,
                warna: warnaIkon,
                bulat: true,
              ),
              const SizedBox(height: AppSpace.md),
              Text(judul, style: text.titleSmall),
              const SizedBox(height: 2),
              Text(isi, style: text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _KartuKendaraan extends StatelessWidget {
  const _KartuKendaraan({required this.utama, required this.onBukaPengingat});

  final Vehicle? utama;
  final void Function(Vehicle) onBukaPengingat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final kendaraan = utama;

    if (kendaraan == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: _kotak(p),
        child: Row(
          children: [
            _KotakIkon(
              ikon: AppIcons.garage,
              latar: p.surfaceSubtle,
              warna: p.textSecondary,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                'Belum ada kendaraan. Tambahkan supaya montir tahu kendaraanmu.',
                style: text.bodySmall,
              ),
            ),
            TextButton(
              onPressed: () async {
                final garasi = context.read<GarasiProvider>();
                final baru = await Navigator.of(context).push<Vehicle>(
                  MaterialPageRoute(
                    builder: (_) => const TambahKendaraanScreen(),
                  ),
                );
                if (baru != null) await garasi.muat();
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      // Garis tepi digambar di atas isi supaya tidak tertimpa baris pengingat.
      foregroundDecoration: _kotak(p, latar: Colors.transparent),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _KotakIkon(
                  ikon: kendaraan.type == VehicleType.mobil
                      ? AppIcons.car
                      : AppIcons.motorcycle,
                  latar: p.brandTint,
                  warna: p.primary,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kendaraan.nama, style: text.titleSmall),
                      Text(
                        kendaraan.plateNumber,
                        style: text.bodySmall?.copyWith(
                          fontFamily: kFontMono,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          BarisPengingat(
            kendaraan: kendaraan,
            onTap: () => onBukaPengingat(kendaraan),
          ),
        ],
      ),
    );
  }
}

class _KartuRiwayat extends StatelessWidget {
  const _KartuRiwayat({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final waktu = (order.completedAt ?? order.createdAt).toLocal();
    final tanggal = formatTanggal(waktu);
    final harga = order.finalPrice ?? order.estimatedPrice;

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: _kotak(p),
      child: Row(
        children: [
          _KotakIkon(
            ikon: AppIconsFill.checkCircle,
            latar: p.successTint,
            warna: p.success,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.judul,
                  style: text.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${order.namaKendaraan ?? order.serviceType.label} • $tanggal',
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (harga != null)
                Text(
                  formatRupiah(harga),
                  style: text.labelMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              const SizedBox(height: AppSpace.xxs),
              const StatusChip(label: 'Selesai', tone: ChipTone.success),
            ],
          ),
        ],
      ),
    );
  }
}
