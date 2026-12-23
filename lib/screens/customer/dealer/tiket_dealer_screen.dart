import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/constants.dart';
import '../../../core/format.dart';
import '../../../core/pesan_error.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../models/vehicle.dart';
import '../../../providers/tiket_dealer_provider.dart';
import '../../../services/dealer_service.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/dialog_batal.dart';
import '../../../widgets/error_banner.dart';
import '../../../widgets/icon_tile.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/qr_booking.dart';
import '../../../widgets/status_chip.dart';
import 'booking_dealer_screen.dart';
import 'ubah_jadwal_dealer_screen.dart';

const _alasanBatalDealer = [
  'Jadwal saya berubah',
  'Mau pilih dealer lain',
  'Mau servis lewat montir saja',
  'Lainnya',
];

/// Layar 44 Tiket Dealer: kode booking & QR, jadwal, alamat, biaya, dan
/// status. [baru] = dibuka tepat setelah booking dibuat.
class TiketDealerScreen extends StatefulWidget {
  const TiketDealerScreen({
    super.key,
    required this.booking,
    this.baru = false,
  });

  final BookingDealer booking;
  final bool baru;

  @override
  State<TiketDealerScreen> createState() => _TiketDealerScreenState();
}

class _TiketDealerScreenState extends State<TiketDealerScreen> {
  late BookingDealer _booking = widget.booking;
  bool _memproses = false;
  String? _galat;

  void _pakai(BookingDealer baru) {
    context.read<TiketDealerProvider>().perbarui(baru);
    setState(() => _booking = baru);
  }

  Future<void> _jalankan(
    Future<BookingDealer> Function(DealerService) aksi,
  ) async {
    setState(() {
      _memproses = true;
      _galat = null;
    });
    try {
      final hasil = await aksi(context.read<DealerService>());
      if (mounted) _pakai(hasil);
    } catch (e) {
      if (mounted) setState(() => _galat = pesanError(e));
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _ubahJadwal() async {
    final hasil = await Navigator.of(context).push<BookingDealer>(
      MaterialPageRoute(
        builder: (_) => UbahJadwalDealerScreen(booking: _booking),
      ),
    );
    if (hasil == null || !mounted) return;
    _pakai(hasil);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Jadwal booking diperbarui.')));
  }

  Future<void> _batalkan() async {
    final alasan = await tampilkanDialogBatal(
      context,
      judul: 'Batalkan booking?',
      isi:
          'Slotmu di ${_booking.dealer.nama} akan dilepas. '
          '${_booking.nomorGratis == null ? '' : 'Jatah servis gratismu tidak terpakai. '}'
          'Pilih alasannya:',
      daftarAlasan: _alasanBatalDealer,
      labelTidak: 'Tidak Jadi',
    );
    if (alasan == null) return;
    await _jalankan((d) => d.batalkan(_booking.id, alasan));
  }

  Future<void> _lanjutkanSimulasi() async {
    int? km;
    if (_booking.status == StatusDealer.dikerjakan) {
      km = await showDialog<int>(
        context: context,
        builder: (_) => const _DialogOdometer(),
      );
      if (km == null) return;
    }
    await _jalankan((d) => d.lanjutkan(_booking.id, odometerKm: km));
  }

  void _lihatPesanan() {
    final tiket = context.read<TiketDealerProvider>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    tiket.lihatPesanan();
  }

  void _bukaPeta() {
    final l = _booking.dealer.lokasi;
    launchUrl(
      Uri.parse(
        'geo:${l.latitude},${l.longitude}?q=${l.latitude},${l.longitude}',
      ),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _booking;
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bisaDiubah = b.status == StatusDealer.dikonfirmasi;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tiket Dealer'),
        automaticallyImplyLeading: !widget.baru,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          AppSpace.xs,
          AppSpace.pageMargin,
          AppSpace.lg,
        ),
        children: [
          _Kepala(booking: b),
          const SizedBox(height: AppSpace.md),
          _KartuTiket(booking: b, onBukaPeta: _bukaPeta),
          if (b.status == StatusDealer.dikonfirmasi) ...[
            const SizedBox(height: AppSpace.sm),
            _Petunjuk(
              b.keRumah
                  ? 'Tunjukkan kode ini saat petugas dealer datang.'
                  : 'Tunjukkan kode ini ke petugas servis.',
            ),
          ],
          if (b.status != StatusDealer.dibatalkan) ...[
            const SizedBox(height: AppSpace.sm),
            _KartuStatus(status: b.status),
          ],
          const SizedBox(height: AppSpace.sm),
          RingkasanBiayaDealer(
            biayaJasa: b.biayaJasa,
            biayaKunjungan: b.biayaKunjungan,
            sukuCadang: b.estimasiSukuCadang,
          ),
          if (_galat != null) ...[
            const SizedBox(height: AppSpace.sm),
            ErrorBanner(pesan: _galat!),
          ],
          const SizedBox(height: AppSpace.md),
          if (kShowDemoTools && b.status.berjalan) ...[
            OutlinedButton.icon(
              onPressed: _memproses ? null : _lanjutkanSimulasi,
              icon: const Icon(AppIcons.fastForward, size: 20),
              label: const Text('Simulasi: lanjutkan status'),
            ),
            const SizedBox(height: AppSpace.xs),
          ],
          if (widget.baru) ...[
            PrimaryButton(label: 'Lihat Pesanan', onPressed: _lihatPesanan),
            const SizedBox(height: AppSpace.xs),
          ],
          if (bisaDiubah)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _memproses ? null : _ubahJadwal,
                    child: const Text('Ubah Jadwal'),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: p.danger,
                      minimumSize: const Size.fromHeight(AppSpace.touchTarget),
                      textStyle: text.labelLarge,
                    ),
                    onPressed: _memproses ? null : _batalkan,
                    child: const Text(
                      'Batalkan Booking',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          if (widget.baru)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Kembali ke Beranda'),
            ),
        ],
      ),
    );
  }
}

/// Ikon, judul, dan satu kalimat sesuai status.
class _Kepala extends StatelessWidget {
  const _Kepala({required this.booking});

  final BookingDealer booking;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final b = booking;
    final dealer = b.dealer.nama;
    final (IconData ikon, String judul, String isi) = switch (b.status) {
      StatusDealer.dikonfirmasi => (
        AppIcons.checkCircle,
        'Booking dikonfirmasi',
        b.keRumah
            ? 'Petugas $dealer datang ke lokasimu sesuai jadwal.'
            : '$dealer menunggu kedatanganmu.',
      ),
      StatusDealer.diterima => (
        AppIcons.storefront,
        'Kendaraan diterima',
        '$dealer sudah menerima kendaraanmu.',
      ),
      StatusDealer.dikerjakan => (
        AppIcons.wrench,
        'Sedang dikerjakan',
        '$dealer sedang menyervis kendaraanmu.',
      ),
      StatusDealer.selesai => (
        AppIcons.flagCheckered,
        'Servis selesai',
        b.odometerKm == null
            ? 'Terima kasih sudah servis di $dealer.'
            : 'Dicatat petugas dealer di ${formatKm(b.odometerKm!)}.',
      ),
      StatusDealer.dibatalkan => (
        AppIcons.xCircle,
        'Booking dibatalkan',
        'Alasan: ${b.alasanBatal ?? '-'}.',
      ),
    };
    return Column(
      children: [
        IconTile(
          icon: ikon,
          size: 72,
          tone: b.status == StatusDealer.dibatalkan
              ? IconTileTone.navy
              : IconTileTone.brand,
        ),
        const SizedBox(height: AppSpace.sm),
        Text(judul, textAlign: TextAlign.center, style: text.headlineSmall),
        const SizedBox(height: AppSpace.xxs),
        Text(
          isi,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: p.textSecondary),
        ),
      ],
    );
  }
}

class _KartuTiket extends StatelessWidget {
  const _KartuTiket({required this.booking, required this.onBukaPeta});

  final BookingDealer booking;
  final VoidCallback onBukaPeta;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final b = booking;
    final teksBesar = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    final kode = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kode Booking', style: text.bodySmall),
        const SizedBox(height: AppSpace.xxs),
        Text(
          b.kode,
          style: text.titleLarge?.copyWith(
            fontFamily: kFontMono,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        StatusChip(
          label: b.nomorGratis == null
              ? 'Reguler'
              : 'Servis ke-${b.nomorGratis} gratis jasa',
          tone: b.nomorGratis == null ? ChipTone.navy : ChipTone.success,
        ),
      ],
    );
    final qr = b.status.berjalan ? QrBooking(b.kode) : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (teksBesar) ...[
            kode,
            if (qr != null) ...[const SizedBox(height: AppSpace.sm), qr],
          ] else
            Row(
              children: [
                Expanded(child: kode),
                if (qr != null) ...[const SizedBox(width: AppSpace.sm), qr],
              ],
            ),
          Divider(color: p.border, height: AppSpace.lg),
          _Info(
            AppIcons.calendarCheck,
            '${formatJadwal(keWib(b.jadwal))} WIB',
            b.mode.label,
          ),
          _Info(
            AppIcons.storefront,
            b.dealer.nama,
            b.dealer.alamat,
            aksi: b.keRumah
                ? null
                : TextButton(
                    onPressed: onBukaPeta,
                    child: const Text('Buka Peta'),
                  ),
          ),
          if (b.keRumah)
            _Info(
              AppIcons.mapPin,
              b.alamatKunjungan ?? 'Titik lokasimu di peta',
              'Lokasi kunjungan',
            ),
          _Info(
            b.jenisKendaraan == VehicleType.mobil
                ? AppIcons.car
                : AppIcons.motorcycle,
            [
              b.namaKendaraan ?? 'Kendaraan sudah dihapus',
              ?b.platNomor,
            ].join(' • '),
            b.namaPaket,
            terakhir: b.catatan == null,
          ),
          if (b.catatan != null)
            _Info(AppIcons.notePencil, 'Catatan', b.catatan!, terakhir: true),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(
    this.ikon,
    this.judul,
    this.isi, {
    this.aksi,
    this.terakhir = false,
  });

  final IconData ikon;
  final String judul;
  final String isi;
  final Widget? aksi;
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
                Text(isi, style: text.bodySmall),
              ],
            ),
          ),
          ?aksi,
        ],
      ),
    );
  }
}

class _Petunjuk extends StatelessWidget {
  const _Petunjuk(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: p.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.brandBorder),
      ),
      child: Row(
        children: [
          Icon(AppIcons.info, size: 20, color: p.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Text(teks, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Empat tahap booking: yang sudah lewat bercentang, yang sekarang ditebalkan.
class _KartuStatus extends StatelessWidget {
  const _KartuStatus({required this.status});

  final StatusDealer status;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final sekarang = StatusDealer.tahap.indexOf(status);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status Booking', style: text.titleSmall),
          for (final (i, s) in StatusDealer.tahap.indexed)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Semantics(
                selected: i == sekarang,
                child: Row(
                  children: [
                    Icon(
                      i <= sekarang
                          ? AppIconsFill.checkCircle
                          : AppIcons.circle,
                      size: 20,
                      color: i <= sekarang ? p.success : p.textSecondary,
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: Text(
                        s.label,
                        style: i == sekarang
                            ? text.titleSmall
                            : text.bodyMedium?.copyWith(color: p.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Simulasi catatan petugas dealer saat servis selesai.
class _DialogOdometer extends StatefulWidget {
  const _DialogOdometer();

  @override
  State<_DialogOdometer> createState() => _DialogOdometerState();
}

class _DialogOdometerState extends State<_DialogOdometer> {
  final _km = TextEditingController();

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final km = int.tryParse(_km.text);
    return AlertDialog(
      title: const Text('Selesaikan servis'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Simulasi: petugas dealer mencatat odometer kendaraan.'),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _km,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Contoh: 3900',
              suffixText: 'km',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: km == null ? null : () => Navigator.of(context).pop(km),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
