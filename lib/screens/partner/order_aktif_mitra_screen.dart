import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_icons.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/estimasi.dart';
import '../../core/format.dart';
import '../../core/teks_bayar.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/service_package.dart';
import '../../providers/mitra_provider.dart';
import '../../providers/order_aktif_mitra_provider.dart';
import '../../widgets/ambil_foto.dart';
import '../../widgets/baris_bayar_mitra.dart';
import '../../widgets/dialog_batal.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/foto_order.dart';
import '../../widgets/icon_tile.dart';
import '../../widgets/peta_osm.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/tombol_chat.dart';
import 'sheet_butuh_derek.dart';

/// Order Aktif mitra (layar 9): peta pelanggan, info order, satu tombol
/// status besar yang labelnya selalu menyebut langkah berikutnya.
class OrderAktifMitraScreen extends StatelessWidget {
  const OrderAktifMitraScreen({super.key, required this.pengurus});

  /// Milik MitraProvider: tetap bekerja setelah layar ini ditutup.
  final OrderAktifMitraProvider pengurus;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(value: pengurus, child: const _Isi());
  }
}

/// Membuka layar Order Aktif dan memuat ulang Beranda setelah ditutup.
Future<void> bukaOrderAktif(BuildContext context, Order order) async {
  final mitra = context.read<MitraProvider>();
  final pengurus = mitra.bukaOrder(order);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderAktifMitraScreen(pengurus: pengurus),
    ),
  );
  mitra.tutupOrder(order.id);
  await mitra.segarkanAktif();
}

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final _peta = MapController();
  late final _kamera = PemaskanKamera(_peta);

  @override
  void dispose() {
    _peta.dispose();
    super.dispose();
  }

  Future<void> _tekanTombolUtama(OrderAktifMitraProvider om) async {
    if (om.order.status == OrderStatus.inProgress) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ChangeNotifierProvider.value(
          value: om,
          child: const _FormSelesai(),
        ),
      );
    } else {
      await om.majukan();
    }
  }

  Future<void> _batalkan(OrderAktifMitraProvider om) async {
    final servis = om.order.serviceType == ServiceType.routine;
    final alasan = await tampilkanDialogBatal(
      context,
      judul: 'Batalkan order ini?',
      isi: servis
          ? 'Pelanggan diberi tahu dan diminta memilih mitra lain. Pilih '
                'alasannya:'
          : 'Order dikembalikan ke pencarian supaya mitra lain bisa '
                'mengambilnya. Pilih alasannya:',
      daftarAlasan: alasanBatalMitra,
    );
    if (alasan == null || !mounted) return;
    final berhasil = await om.batalkan(alasan);
    if (berhasil && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            servis
                ? 'Order dibatalkan. Pelanggan sudah diberi tahu.'
                : 'Order dibatalkan dan dikembalikan ke pencarian.',
          ),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final om = context.watch<OrderAktifMitraProvider>();
    final o = om.order;

    if (o.status == OrderStatus.completed) return _Selesai(order: o);
    if (o.status == OrderStatus.cancelled ||
        o.status == OrderStatus.searching) {
      return _TidakAktif(order: o);
    }

    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final dituju = o.titikDituju;
    final tujuan = o.titikTujuan;
    final mitra = om.posisi;
    _kamera.ikuti(dituju, mitra);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, ukuran) {
          final tinggiPeta = ukuran.maxHeight * 0.42;
          return SizedBox.expand(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: tinggiPeta,
                  child: PetaOsm(
                    controller: _peta,
                    pusatAwal: dituju,
                    zoomAwal: 15,
                    tampilkanAtribusi: false,
                    penanda: [
                      if (tujuan == null)
                        penandaTujuan(context, o.titikJemput)
                      else ...[
                        penandaJemput(context, o.titikJemput),
                        penandaAntar(context, tujuan),
                      ],
                      if (mitra != null)
                        penandaMitra(
                          context,
                          mitra,
                          ikon: o.derek ? AppIconsFill.truck : null,
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: tinggiPeta - 52,
                  right: AppSpace.sm,
                  child: const AtribusiOsm(),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: IconButton.filled(
                      tooltip: 'Kembali',
                      style: IconButton.styleFrom(
                        fixedSize: const Size.square(AppSpace.touchTarget),
                        backgroundColor: p.surface,
                        foregroundColor: p.navy,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(AppIcons.arrowLeft),
                    ),
                  ),
                ),
                Positioned.fill(
                  top: tinggiPeta - 24,
                  child: Material(
                    color: p.surface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadius.xl),
                      ),
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.pageMargin,
                        AppSpace.lg,
                        AppSpace.pageMargin,
                        AppSpace.lg,
                      ),
                      children: [
                        Wrap(
                          spacing: AppSpace.xs,
                          runSpacing: AppSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusChip(
                              label: o.labelStatus,
                              tone: ChipTone.navy,
                              icon: AppIcons.clockCountdown,
                            ),
                            if (kShowDemoTools && om.bergerak)
                              ActionChip(
                                avatar: Icon(
                                  om.sedangSimulasi
                                      ? AppIcons.pause
                                      : AppIcons.play,
                                  size: 18,
                                ),
                                label: Text(
                                  om.sedangSimulasi
                                      ? 'Simulasi berjalan…'
                                      : 'Demo: Simulasi Perjalanan',
                                ),
                                onPressed: om.sedangSimulasi
                                    ? null
                                    : om.mulaiSimulasi,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        _KartuPelanggan(order: o),
                        const SizedBox(height: AppSpace.md),
                        _BarisInfo(
                          ikon: AppIcons.wallet,
                          label: 'Estimasi pendapatanmu',
                          nilai: o.estimasiPendapatanMitra == null
                              ? '-'
                              : formatRupiah(o.estimasiPendapatanMitra!),
                        ),
                        const SizedBox(height: AppSpace.xs),
                        BarisBayarMitra(order: o),
                        const SizedBox(height: AppSpace.sm),
                        Container(
                          padding: const EdgeInsets.all(AppSpace.sm),
                          decoration: BoxDecoration(
                            color: p.surfaceSubtle,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
                            children: [
                              Icon(AppIcons.info, color: p.textSecondary),
                              const SizedBox(width: AppSpace.xs),
                              Expanded(
                                child: Text(
                                  'Langkah berikutnya: ${om.langkahBerikutnya}',
                                  style: text.bodyMedium?.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (om.galat != null) ...[
                          const SizedBox(height: AppSpace.sm),
                          ErrorBanner(pesan: om.galat!),
                        ],
                        if (o.menungguJawabanDerek) ...[
                          const SizedBox(height: AppSpace.sm),
                          _MenungguJawaban(
                            isi:
                                'Kamu menyarankan derek ke '
                                '${o.saranDerek!.alamatTujuan ?? 'titik tujuan di peta'} '
                                'karena ${o.saranDerek!.alasan.toLowerCase()}.',
                            labelTarik: 'Tarik Saran Derek',
                            onTarik: om.memproses ? null : om.tarikSaranDerek,
                          ),
                        ],
                        if (o.menungguJawabanHarga) ...[
                          const SizedBox(height: AppSpace.sm),
                          _MenungguJawaban(
                            isi:
                                'Kamu mengajukan harga '
                                '${formatRupiah(o.ajuanHarga!.harga)}. Alasan: '
                                '${o.ajuanHarga!.alasan}',
                            labelTarik: 'Tarik Ajuan Harga',
                            onTarik: om.memproses ? null : om.tarikHarga,
                          ),
                        ],
                        if (om.bisaSarankanDerek) ...[
                          const SizedBox(height: AppSpace.xs),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              minimumSize: const Size.fromHeight(
                                AppSpace.touchTarget,
                              ),
                            ),
                            onPressed: om.memproses
                                ? null
                                : () => tampilkanSheetButuhDerek(context, om),
                            icon: const Icon(AppIcons.truck),
                            label: const Text('Butuh derek?'),
                          ),
                        ],
                        if (o.status.bisaDibatalkan) ...[
                          const SizedBox(height: AppSpace.sm),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: p.danger,
                              minimumSize: const Size.fromHeight(
                                AppSpace.touchTarget,
                              ),
                            ),
                            onPressed: om.memproses
                                ? null
                                : () => _batalkan(om),
                            child: const Text('Batalkan Order'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: om.labelTombol == null
          ? null
          : _BarBawah(
              child: PrimaryButton(
                label: om.labelTombol!,
                icon: o.status == OrderStatus.inProgress
                    ? AppIcons.checkCircle
                    : AppIcons.arrowRight,
                isLoading: om.memproses,
                loadingLabel: 'Menyimpan…',
                onPressed: () => _tekanTombolUtama(om),
              ),
            ),
    );
  }
}

class _BarBawah extends StatelessWidget {
  const _BarBawah({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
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
      child: SafeArea(top: false, child: child),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  const _BarisInfo({
    required this.ikon,
    required this.label,
    required this.nilai,
  });

  final IconData ikon;
  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(ikon, color: p.navy),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(
            label,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
        ),
        Text(
          nilai,
          style: text.titleMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Saran derek atau ajuan harga yang belum dijawab pelanggan.
class _MenungguJawaban extends StatelessWidget {
  const _MenungguJawaban({
    required this.isi,
    required this.labelTarik,
    required this.onTarik,
  });

  final String isi;
  final String labelTarik;
  final VoidCallback? onTarik;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.brandTint,
        border: Border.all(color: p.brandBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Menunggu persetujuan pelanggan', style: text.titleSmall),
          const SizedBox(height: AppSpace.xxs),
          Text(
            isi,
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: onTarik,
            child: Text(labelTarik),
          ),
        ],
      ),
    );
  }
}

/// Pelanggan, kendaraan, kendala, alamat, dan tombol chat, telepon & navigasi.
class _KartuPelanggan extends StatelessWidget {
  const _KartuPelanggan({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final r = order.relasi;
    final hp = r.hpPelanggan;
    final dituju = order.titikDituju;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.namaPelanggan ?? 'Pelanggan',
                      style: text.titleMedium,
                    ),
                    if (r.namaKendaraan != null)
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${r.namaKendaraan}  '),
                            if (r.platNomor != null)
                              TextSpan(
                                text: r.platNomor,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              TombolChat(order: order, lawan: 'pelanggan'),
              if (hp != null) ...[
                const SizedBox(width: AppSpace.xs),
                IconButton.outlined(
                  tooltip: 'Telepon pelanggan',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(AppSpace.touchTarget),
                  ),
                  onPressed: () => launchUrl(Uri(scheme: 'tel', path: hp)),
                  icon: const Icon(AppIcons.phone),
                ),
              ],
            ],
          ),
          const Divider(height: AppSpace.lg),
          Text(order.judul, style: text.titleSmall),
          if (order.scheduledAt != null)
            Text(
              'Jadwal: ${formatJadwal(order.scheduledAt!)}',
              style: text.bodyMedium,
            ),
          if (order.issueDescription != null &&
              order.issueDescription!.isNotEmpty)
            Text(
              order.issueDescription!,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          if (order.issuePhotoPath != null) ...[
            const SizedBox(height: AppSpace.sm),
            FotoOrder(
              path: order.issuePhotoPath!,
              label: 'Foto kerusakan dari pelanggan',
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(AppIcons.mapPin, size: 20, color: p.danger),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Text(
                  order.pickupAddress ?? 'Lokasi di peta',
                  style: text.bodyMedium,
                ),
              ),
            ],
          ),
          if (order.titikTujuan != null) ...[
            const SizedBox(height: AppSpace.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.flag, size: 20, color: p.primary),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(
                    'Antar ke: ${order.dropoffAddress ?? 'titik tujuan di peta'}',
                    style: text.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: () => launchUrl(
              Uri.parse(
                'geo:${dituju.latitude},${dituju.longitude}'
                '?q=${dituju.latitude},${dituju.longitude}',
              ),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(AppIcons.navigationArrow),
            label: Text(
              order.derek && order.status == OrderStatus.inProgress
                  ? 'Navigasi ke Tujuan'
                  : 'Buka Navigasi',
            ),
          ),
        ],
      ),
    );
  }
}

/// Form "Selesai": foto bukti wajib, harga final, dan odometer (wajib untuk
/// Servis Berkala, karena menjadi dasar pengingat servis berikutnya).
class _FormSelesai extends StatefulWidget {
  const _FormSelesai();

  @override
  State<_FormSelesai> createState() => _FormSelesaiState();
}

class _FormSelesaiState extends State<_FormSelesai> {
  late final TextEditingController _harga;
  final _odometer = TextEditingController();
  final _alasan = TextEditingController();
  Uint8List? _foto;

  @override
  void initState() {
    super.initState();
    final o = context.read<OrderAktifMitraProvider>().order;
    // Kendaraan yang diderek ditagih biaya cek tetap, jadi tidak diisi mitra.
    final disetujui = o.ajuanHarga?.jawaban == JawabanHarga.disetujui;
    final harga = o.derekDisetujui
        ? o.biayaCek
        : disetujui
        ? o.ajuanHarga!.harga
        : o.estimatedPrice;
    _harga = TextEditingController(text: harga?.toString() ?? '');
  }

  @override
  void dispose() {
    _harga.dispose();
    _odometer.dispose();
    _alasan.dispose();
    super.dispose();
  }

  int? get _nilaiHarga => int.tryParse(_harga.text);
  int? get _nilaiOdometer => int.tryParse(_odometer.text);

  bool get _servis =>
      context.read<OrderAktifMitraProvider>().order.serviceType ==
      ServiceType.routine;
  bool get _diderek =>
      context.read<OrderAktifMitraProvider>().order.derekDisetujui;
  bool get _wajibOdometer => _servis && !_diderek;

  Future<void> _simpan(OrderAktifMitraProvider om) async {
    final foto = _foto, harga = _nilaiHarga;
    if (foto == null || harga == null || harga <= 0) return;
    if (_wajibOdometer && _nilaiOdometer == null) return;
    final berhasil = await om.selesai(
      foto: foto,
      hargaFinal: harga,
      odometerKm: _nilaiOdometer,
    );
    if (berhasil && mounted) Navigator.of(context).pop();
  }

  /// Harga jauh di atas estimasi: pelanggan harus setuju dulu. Foto dan
  /// odometer diisi nanti, setelah ada jawaban.
  Future<void> _ajukan(OrderAktifMitraProvider om, int harga) async {
    final berhasil = await om.ajukanHarga(
      harga: harga,
      alasan: _alasan.text.trim(),
    );
    if (berhasil && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final om = context.watch<OrderAktifMitraProvider>();
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final harga = _nilaiHarga;
    final batas = om.order.batasHarga;
    final perluSetuju = !_diderek && harga != null && harga > batas;
    final bersih = harga == null ? null : pendapatanBersih(harga);
    final diderek = _diderek;
    final siap =
        _foto != null &&
        harga != null &&
        harga > 0 &&
        (!_wajibOdometer || _nilaiOdometer != null);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          0,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              diderek ? 'Tutup Order' : 'Selesaikan Order',
              style: text.headlineSmall,
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              diderek
                  ? 'Foto kondisi kendaraan wajib, sebagai dasar kenapa '
                        'kendaraan ini diderek.'
                  : om.order.derek
                  ? 'Foto kendaraan di tujuan wajib, supaya pelanggan bisa '
                        'melihat buktinya.'
                  : 'Foto hasil kerja wajib, supaya pelanggan bisa melihat '
                        'buktinya.',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.md),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              onTap: () async {
                final foto = await ambilFoto(context);
                if (foto != null) setState(() => _foto = foto);
              },
              child: Container(
                height: 160,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  border: Border.all(color: p.border),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: _foto == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(AppIcons.camera, size: 32, color: p.navy),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            diderek
                                ? 'Foto Kondisi Kendaraan'
                                : 'Foto Bukti Pekerjaan',
                            style: text.titleSmall,
                          ),
                          Text(
                            'Wajib',
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : Image.memory(_foto!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (diderek)
              _BarisInfo(
                ikon: AppIcons.receipt,
                label: 'Biaya cek (tetap)',
                nilai: formatRupiah(om.order.biayaCek),
              )
            else
              TextField(
                controller: _harga,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8), // < Rp100 juta
                ],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Harga final (Rp)',
                  helperText: _servis
                      ? 'Termasuk jasa, suku cadang, dan biaya kunjungan.'
                      : om.order.derek
                      ? 'Tarif dasar dan jarak antar.'
                      : 'Termasuk jasa, suku cadang, dan biaya jarak.',
                ),
              ),
            // Derek tidak menyervis kendaraan, jadi odometer tidak ditanyakan.
            if (!om.order.derek && !diderek) ...[
              const SizedBox(height: AppSpace.sm),
              TextField(
                controller: _odometer,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: _wajibOdometer
                      ? 'Odometer (km)'
                      : 'Odometer (km), opsional',
                  helperText: 'Dipakai untuk pengingat servis pelanggan.',
                ),
              ),
            ],
            const SizedBox(height: AppSpace.md),
            _BarisInfo(
              ikon: AppIcons.wallet,
              label: 'Pendapatanmu (90%)',
              nilai: bersih == null ? '-' : formatRupiah(bersih),
            ),
            if (perluSetuju) ...[
              const SizedBox(height: AppSpace.md),
              Text(
                'Harga di atas ${formatRupiah(batas)} perlu persetujuan '
                'pelanggan dulu. Tulis alasannya:',
                style: text.bodyMedium,
              ),
              const SizedBox(height: AppSpace.xs),
              TextField(
                controller: _alasan,
                maxLength: 200,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Alasan harga naik',
                  hintText: 'Mis. aki juga harus diganti',
                ),
              ),
            ] else if (harga != null && harga > 0) ...[
              const SizedBox(height: AppSpace.xs),
              BarisBayarMitra(
                order: om.order,
                teks: om.order.kalimatSelesaiMitra(harga),
              ),
            ],
            if (om.galat != null) ...[
              const SizedBox(height: AppSpace.sm),
              ErrorBanner(pesan: om.galat!),
            ],
            const SizedBox(height: AppSpace.md),
            if (perluSetuju)
              PrimaryButton(
                label: 'Minta Persetujuan',
                icon: AppIcons.arrowRight,
                isLoading: om.memproses,
                loadingLabel: 'Mengirim…',
                onPressed: _alasan.text.trim().isEmpty
                    ? null
                    : () => _ajukan(om, harga),
              )
            else
              PrimaryButton(
                label: diderek ? 'Tutup Order' : 'Selesaikan Order',
                icon: AppIcons.checkCircle,
                isLoading: om.memproses,
                loadingLabel: 'Mengunggah…',
                onPressed: siap ? () => _simpan(om) : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Selesai extends StatelessWidget {
  const _Selesai({required this.order});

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
              Text('Order selesai!', style: text.headlineSmall),
              const SizedBox(height: AppSpace.xs),
              Text(
                'Kerja bagus. ${order.kalimatHasilMitra}',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: AppSpace.lg),
              _BarisInfo(
                ikon: AppIcons.receipt,
                label: 'Harga final',
                nilai: formatRupiah(order.finalPrice ?? 0),
              ),
              const SizedBox(height: AppSpace.xs),
              _BarisInfo(
                ikon: AppIcons.wallet,
                label: 'Pendapatanmu (bersih 90%)',
                nilai: formatRupiah(order.partnerEarning ?? 0),
              ),
              const Spacer(),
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

/// Order dibatalkan pelanggan (atau sudah tidak aktif).
class _TidakAktif extends StatelessWidget {
  const _TidakAktif({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final olehPelanggan = order.cancelReason == CancelReason.customer;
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
                olehPelanggan
                    ? 'Pelanggan membatalkan order'
                    : 'Order tidak aktif lagi',
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                olehPelanggan && order.cancelNote != null
                    ? 'Alasan: ${order.cancelNote}. Kamu bisa menerima order lain.'
                    : 'Kamu bisa menerima order lain dari Beranda.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              const Spacer(),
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
