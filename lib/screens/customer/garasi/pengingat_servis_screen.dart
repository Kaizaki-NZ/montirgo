import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/catatan_servis.dart';
import '../../../models/dealer.dart';
import '../../../models/order.dart';
import '../../../models/service_package.dart';
import '../../../models/vehicle.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/garasi_provider.dart';
import '../../../providers/lokasi_provider.dart';
import '../../../services/catalog_service.dart';
import '../../../services/dealer_service.dart';
import '../../../services/order_service.dart';
import '../../../services/vehicle_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';
import '../pilih_lokasi_screen.dart';
import '../servis/pilih_cara_servis_screen.dart';
import 'isian_servis_terakhir.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Satu baris Riwayat Perawatan, dari pesanan mitra atau booking dealer.
typedef _Riwayat = ({String judul, DateTime waktu, int? km, int? harga});

/// Layar 17 Pengingat Servis (Stitch 17): target km tiap paket Servis Berkala
/// untuk satu kendaraan, plus riwayat perawatannya. Tanpa hitung mundur hari.
class PengingatServisScreen extends StatefulWidget {
  const PengingatServisScreen({super.key, required this.kendaraan});

  /// Isi awal; yang terbaru dibaca dari [GarasiProvider].
  final Vehicle kendaraan;

  /// Garasi milik kerangka pelanggan ikut dibagikan ke layar ini, jadi
  /// perubahan di sini langsung terlihat di Beranda dan Garasi.
  static Future<void> buka(BuildContext context, Vehicle kendaraan) {
    final garasi = context.read<GarasiProvider>();
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: garasi,
          child: PengingatServisScreen(kendaraan: kendaraan),
        ),
      ),
    );
  }

  @override
  State<PengingatServisScreen> createState() => _PengingatServisScreenState();
}

class _PengingatServisScreenState extends State<PengingatServisScreen> {
  static const _maksRiwayat = 5;

  List<ServicePackage>? _paket;
  String? _galat;
  List<_Riwayat>? _riwayat;

  @override
  void initState() {
    super.initState();
    _muatPaket();
    _muatRiwayat();
    // Servis bisa saja baru selesai sejak Garasi terakhir dimuat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<GarasiProvider>().muat();
    });
  }

  Future<void> _muatPaket() async {
    try {
      final hasil = await context.read<CatalogService>().paket(
        ServiceType.routine,
        widget.kendaraan.type,
      );
      if (!mounted) return;
      setState(() {
        _paket = hasil.where((p) => p.intervalKm != null).toList();
        _galat = null;
      });
    } catch (e) {
      if (mounted) setState(() => _galat = pesanError(e));
    }
  }

  /// Pelengkap: bila gagal dimuat, bagiannya cukup tidak ditampilkan.
  Future<void> _muatRiwayat() async {
    final akun = context.read<AuthProvider>().profile?.id;
    if (akun == null) return;
    final id = widget.kendaraan.id;
    try {
      final (pesanan, dealer) = await (
        context.read<OrderService>().daftarPelanggan(akun),
        context.read<DealerService>().daftar(),
      ).wait;
      final hasil = <_Riwayat>[
        for (final o in pesanan)
          if (o.vehicleId == id &&
              o.status == OrderStatus.completed &&
              !o.derek)
            (
              judul: o.judul,
              waktu: o.completedAt ?? o.createdAt,
              km: o.odometerKm,
              harga: o.finalPrice,
            ),
        for (final b in dealer)
          if (b.kendaraanId == id && b.status == StatusDealer.selesai)
            (
              judul: 'Servis di ${b.dealer.nama}',
              waktu: b.diperbarui ?? b.jadwal,
              km: b.odometerKm,
              harga: null, // dibayar di dealer
            ),
      ]..sort((a, b) => b.waktu.compareTo(a.waktu));
      if (mounted) setState(() => _riwayat = hasil.take(_maksRiwayat).toList());
    } catch (_) {}
  }

  Future<void> _jadwalkan(Vehicle v, ServicePackage paket) async {
    final lokasi = context.read<LokasiProvider>();
    final navigator = Navigator.of(context);
    if (lokasi.posisi == null) {
      final hasil = await navigator.push<LokasiTerpilih>(
        MaterialPageRoute(builder: (_) => const PilihLokasiScreen()),
      );
      if (hasil == null) return;
      await lokasi.pilihManual(hasil.titik, alamat: hasil.alamat);
    }
    final posisi = lokasi.posisi;
    if (posisi == null || !mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => PilihCaraServisScreen(
          lokasi: posisi,
          alamat: lokasi.alamat,
          kendaraanId: v.id,
          paketId: paket.id,
        ),
      ),
    );
    if (!mounted) return;
    context.read<GarasiProvider>().muat();
    _muatRiwayat();
  }

  Future<void> _isiKm(
    Vehicle v,
    ServicePackage paket,
    CatatanServis? lama,
  ) async {
    final garasi = context.read<GarasiProvider>();
    final tersimpan = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SheetIsiKm(kendaraan: v, paket: paket, lama: lama),
    );
    if (tersimpan ?? false) await garasi.muat();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final garasi = context.watch<GarasiProvider>();
    final v =
        garasi.daftar.where((x) => x.id == widget.kendaraan.id).firstOrNull ??
        widget.kendaraan;
    final paket = _paket;
    final riwayat = _riwayat;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat Servis')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.md,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        children: [
          _KartuJudul(kendaraan: v),
          const SizedBox(height: AppSpace.lg),
          Text('Jadwal Perawatan', style: text.titleLarge),
          const SizedBox(height: AppSpace.sm),
          if (_galat != null) ...[
            ErrorBanner(pesan: _galat!),
            const SizedBox(height: AppSpace.xs),
            OutlinedButton(
              onPressed: _muatPaket,
              child: const Text('Coba Lagi'),
            ),
          ] else if (paket == null)
            const Padding(
              padding: EdgeInsets.all(AppSpace.lg),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            for (final p in paket) ...[
              _KartuPaket(
                paket: p,
                catatan: v.catatanServis
                    .where((c) => c.paketId == p.id)
                    .firstOrNull,
                odometer: v.odometerTerakhir,
                onJadwalkan: () => _jadwalkan(v, p),
                onIsiKm: (lama) => _isiKm(v, p, lama),
              ),
              const SizedBox(height: AppSpace.sm),
            ],
          const _Keterangan(),
          if (riwayat != null) ...[
            const SizedBox(height: AppSpace.lg),
            Text('Riwayat Perawatan', style: text.titleLarge),
            const SizedBox(height: AppSpace.sm),
            _KartuRiwayat(riwayat),
          ],
        ],
      ),
    );
  }
}

/// Kartu navy: kendaraan dan km servis terakhir (angka asli dari catatan,
/// bukan odometer saat ini).
class _KartuJudul extends StatelessWidget {
  const _KartuJudul({required this.kendaraan});

  final Vehicle kendaraan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final km = kendaraan.odometerTerakhir;
    const redup = Color(0xFFCBD5E1);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2A41),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Wrap(
        spacing: AppSpace.md,
        runSpacing: AppSpace.sm,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  kendaraan.type == VehicleType.mobil
                      ? AppIcons.car
                      : AppIcons.motorcycle,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kendaraan.nama,
                      style: text.titleMedium?.copyWith(color: Colors.white),
                    ),
                    Text(
                      kendaraan.plateNumber,
                      style: text.bodySmall?.copyWith(
                        color: redup,
                        fontFamily: kFontMono,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Km servis terakhir',
                style: text.bodySmall?.copyWith(color: redup),
              ),
              Text(
                km == null ? 'Belum dicatat' : formatKm(km),
                style: text.titleMedium?.copyWith(
                  color: Colors.white,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KartuPaket extends StatelessWidget {
  const _KartuPaket({
    required this.paket,
    required this.catatan,
    required this.odometer,
    required this.onJadwalkan,
    required this.onIsiKm,
  });

  final ServicePackage paket;
  final CatatanServis? catatan;
  final int? odometer;
  final VoidCallback onJadwalkan;
  final void Function(CatatanServis? lama) onIsiKm;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final c = catatan;
    final tiap = 'tiap ${formatKm(paket.intervalKm!)}';
    final bisaIsi = c == null || c.diisiSendiri;
    final oli = paket.namaKendala.toLowerCase().contains('oli');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.brandTint,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  oli ? AppIcons.drop : AppIcons.wrench,
                  size: 24,
                  color: p.primary,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(paket.namaKendala, style: text.titleMedium),
                    const SizedBox(height: 2),
                    if (c == null)
                      Text('Belum ada catatan', style: text.bodyMedium)
                    else
                      Text.rich(
                        TextSpan(
                          text: 'Berikutnya di ',
                          children: [
                            TextSpan(
                              text: formatKm(c.targetKm),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        style: text.bodyMedium?.copyWith(
                          color: p.navy,
                          fontFeatures: _tabular,
                        ),
                      ),
                    if (c != null && c.sudahWaktunya(odometer)) ...[
                      const SizedBox(height: AppSpace.xxs),
                      const StatusChip(
                        label: 'Sudah waktunya',
                        tone: ChipTone.danger,
                        icon: AppIcons.warningCircle,
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      c == null
                          ? 'Dianjurkan $tiap'
                          : [
                              'Terakhir: ${formatKm(c.km)}',
                              if (c.tanggal != null) formatTanggal(c.tanggal!),
                              tiap,
                            ].join(' • '),
                      style: text.bodySmall?.copyWith(fontFeatures: _tabular),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              if (bisaIsi) ...[
                Expanded(
                  child: TextButton(
                    onPressed: () => onIsiKm(c),
                    child: Text(c == null ? 'Isi Km' : 'Ubah Km'),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
              ],
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: onJadwalkan,
                  child: const Text('Jadwalkan Servis'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Keterangan extends StatelessWidget {
  const _Keterangan();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.info, size: 18, color: p.brand),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(
              'Cocokkan dengan angka odometer di kendaraanmu. Km terakhir '
              'diperbarui otomatis setiap servis lewat MontirGo. Jaraknya '
              'anjuran umum; ikuti buku pedoman kendaraan bila berbeda.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuRiwayat extends StatelessWidget {
  const _KartuRiwayat(this.riwayat);

  final List<_Riwayat> riwayat;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    if (riwayat.isEmpty) {
      return Text(
        'Belum ada servis lewat MontirGo untuk kendaraan ini.',
        style: text.bodyMedium?.copyWith(color: p.textSecondary),
      );
    }
    return AppCard(
      child: Column(
        children: [
          for (final (i, r) in riwayat.indexed) ...[
            if (i > 0) Divider(height: AppSpace.lg, color: p.border),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.judul, style: text.titleSmall),
                      Text(
                        [
                          formatTanggal(r.waktu),
                          if (r.km != null) formatKm(r.km!),
                        ].join(' • '),
                        style: text.bodySmall?.copyWith(fontFeatures: _tabular),
                      ),
                    ],
                  ),
                ),
                if (r.harga != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  Text(
                    formatRupiah(r.harga!),
                    style: text.labelMedium?.copyWith(fontFeatures: _tabular),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Isi atau ubah km servis terakhir satu paket. Ditutup dengan true bila
/// tersimpan.
class _SheetIsiKm extends StatefulWidget {
  const _SheetIsiKm({
    required this.kendaraan,
    required this.paket,
    required this.lama,
  });

  final Vehicle kendaraan;
  final ServicePackage paket;
  final CatatanServis? lama;

  @override
  State<_SheetIsiKm> createState() => _SheetIsiKmState();
}

class _SheetIsiKmState extends State<_SheetIsiKm> {
  final _kunci = GlobalKey<FormState>();
  late final _km = TextEditingController(text: widget.lama?.km.toString());
  late DateTime? _tanggal = widget.lama?.tanggal;
  bool _menyimpan = false;
  String? _galat;

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  Future<void> _simpan({bool hapus = false}) async {
    FocusScope.of(context).unfocus();
    if (!hapus && !(_kunci.currentState?.validate() ?? false)) return;
    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      await context.read<VehicleService>().simpanServisTerakhir(
        widget.kendaraan.id,
        km: hapus ? null : int.parse(_km.text.trim()),
        tanggal: hapus ? null : _tanggal,
        paketId: widget.paket.id,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _menyimpan = false;
        _galat = pesanError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          0,
          AppSpace.pageMargin,
          AppSpace.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _kunci,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.paket.namaKendala} terakhir',
                style: text.titleLarge,
              ),
              Text(
                '${widget.kendaraan.nama} • ${widget.kendaraan.plateNumber}',
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpace.md),
              if (_galat != null) ...[
                ErrorBanner(pesan: _galat!),
                const SizedBox(height: AppSpace.sm),
              ],
              IsianServisTerakhir(
                km: _km,
                tanggal: _tanggal,
                onTanggal: (t) => setState(() => _tanggal = t),
                wajib: true,
              ),
              const SizedBox(height: AppSpace.lg),
              PrimaryButton(
                label: 'Simpan',
                loadingLabel: 'Menyimpan…',
                isLoading: _menyimpan,
                onPressed: _menyimpan ? null : _simpan,
              ),
              if (widget.lama != null)
                TextButton(
                  onPressed: _menyimpan ? null : () => _simpan(hapus: true),
                  style: TextButton.styleFrom(foregroundColor: p.danger),
                  child: const Text('Hapus Catatan'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
