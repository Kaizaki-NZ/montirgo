import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_icons.dart';
import '../../../core/colors.dart';
import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/dealer.dart';
import '../../../providers/dealer_provider.dart';
import '../../../providers/tiket_dealer_provider.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/bar_bawah.dart';
import '../../../widgets/field_label.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/status_chip.dart';
import '../pilih_lokasi_screen.dart';
import 'pilih_jadwal_dealer.dart';
import 'tiket_dealer_screen.dart';

/// Layar 43 Booking Dealer: tempat servis, paket, jadwal, catatan, dan
/// ringkasan biaya. Berhasil → langsung ke tiket (layar 44).
class BookingDealerScreen extends StatefulWidget {
  const BookingDealerScreen({super.key});

  @override
  State<BookingDealerScreen> createState() => _BookingDealerScreenState();
}

class _BookingDealerScreenState extends State<BookingDealerScreen> {
  late final _catatan = TextEditingController(
    text: context.read<DealerProvider>().catatan,
  );

  @override
  void dispose() {
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    final navigator = Navigator.of(context);
    final tiket = context.read<TiketDealerProvider>();
    final hasil = await context.read<DealerProvider>().kirim();
    if (hasil == null || !mounted) return;
    tiket.perbarui(hasil);
    // Booking sudah dibuat: tombol kembali dari tiket langsung ke Beranda.
    await navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => TiketDealerScreen(booking: hasil, baru: true),
      ),
      (r) => r.isFirst,
    );
  }

  Future<void> _ubahLokasi(DealerProvider booking) async {
    final hasil = await Navigator.of(context).push<LokasiTerpilih>(
      MaterialPageRoute(
        builder: (_) => PilihLokasiScreen(awal: booking.lokasi),
      ),
    );
    if (hasil != null) booking.ubahLokasi(hasil.titik, alamat: hasil.alamat);
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<DealerProvider>();
    final text = Theme.of(context).textTheme;
    final p = AppPalette.of(context);
    final d = booking.dealer!;
    final keRumah = booking.mode == ModeDealer.keRumah;

    return Scaffold(
      appBar: AppBar(title: const Text('Booking Servis')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.pageMargin),
        children: [
          KartuDealerDipilih(
            dealer: d,
            aksi: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Ganti'),
            ),
          ),
          const FieldLabel('Tempat Servis'),
          _Pilihan(
            judul: ModeDealer.diDealer.label,
            isi: d.alamat,
            nilai: 'Tanpa biaya tambahan',
            dipilih: !keRumah,
            onTap: () => booking.pilihMode(ModeDealer.diDealer),
          ),
          if (d.bisaKeRumah) ...[
            const SizedBox(height: AppSpace.xs),
            _Pilihan(
              judul: ModeDealer.keRumah.label,
              isi: 'Petugas dealer datang ke lokasimu.',
              nilai: '+${formatRupiah(d.biayaKunjungan)}',
              dipilih: keRumah,
              onTap: () => booking.pilihMode(ModeDealer.keRumah),
            ),
          ],
          if (keRumah) ...[
            const FieldLabel('Lokasi Kunjungan'),
            AppCard(
              child: Row(
                children: [
                  Icon(AppIconsFill.mapPin, size: 24, color: p.brand),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      booking.alamat ?? 'Titik lokasimu di peta',
                      style: text.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _ubahLokasi(booking),
                    child: const Text('Ubah'),
                  ),
                ],
              ),
            ),
          ],
          const FieldLabel('Paket'),
          if (booking.bisaGratis) ...[
            _Pilihan(
              judul:
                  'Servis Berkala ke-${booking.kendaraan.freeServiceUsed + 1} '
                  '(Gratis Jasa)',
              isi: 'Pakai satu jatah servis gratis.',
              chip: 'Gratis',
              dipilih: booking.gratis,
              onTap: () => booking.pilihPaket(gratis: true),
            ),
            const SizedBox(height: AppSpace.xs),
          ],
          _Pilihan(
            judul: 'Servis Berkala Reguler',
            isi: booking.bisaGratis
                ? 'Jatah servis gratismu tidak terpakai.'
                : 'Pemeriksaan dan servis rutin sesuai buku servis.',
            nilai: formatRupiah(d.hargaReguler),
            dipilih: !booking.gratis,
            onTap: () => booking.pilihPaket(gratis: false),
          ),
          PilihJadwalDealer(jadwal: booking),
          const FieldLabel('Catatan untuk dealer (opsional)'),
          TextField(
            controller: _catatan,
            onChanged: (v) => booking.catatan = v,
            maxLength: 300,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Contoh: cek rem depan, agak bunyi saat hujan',
            ),
          ),
          const FieldLabel('Ringkasan Biaya'),
          RingkasanBiayaDealer(
            biayaJasa: booking.biayaJasa,
            biayaKunjungan: booking.biayaKunjungan,
            sukuCadang: d.estimasiSukuCadang,
            hargaAsli: booking.gratis ? d.hargaReguler : null,
          ),
        ],
      ),
      bottomNavigationBar: BarBawah(
        galat: booking.galatKirim,
        child: PrimaryButton(
          label: booking.jadwal == null ? 'Pilih Jam Dulu' : 'Booking Sekarang',
          isLoading: booking.mengirim,
          loadingLabel: 'Membuat booking…',
          onPressed: booking.jadwal == null ? null : _kirim,
        ),
      ),
    );
  }
}

/// Dealer terpilih di bagian atas layar 43 dan Ubah Jadwal.
class KartuDealerDipilih extends StatelessWidget {
  const KartuDealerDipilih({super.key, required this.dealer, this.aksi});

  final Dealer dealer;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final jarak = dealer.jarakKm;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.navyTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(AppIcons.storefront, size: 24, color: p.navy),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dealer.nama, style: text.titleSmall),
                Text(
                  'Dealer resmi ${dealer.merek}'
                  '${jarak == null ? '' : ' • ${formatJarak(jarak)}'}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          ?aksi,
        ],
      ),
    );
  }
}

/// Rincian biaya dealer. Semuanya estimasi dan dibayar langsung di dealer.
class RingkasanBiayaDealer extends StatelessWidget {
  const RingkasanBiayaDealer({
    super.key,
    required this.biayaJasa,
    required this.biayaKunjungan,
    required this.sukuCadang,
    this.hargaAsli,
  });

  final int biayaJasa;
  final int biayaKunjungan;
  final int sukuCadang;

  /// Harga jasa yang dicoret bila memakai jatah gratis.
  final int? hargaAsli;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final angka = text.titleSmall?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget baris(String label, Widget nilai) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: text.bodyMedium)),
          const SizedBox(width: AppSpace.sm),
          nilai,
        ],
      ),
    );
    final total = biayaJasa + biayaKunjungan + sukuCadang;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          baris(
            'Jasa servis',
            Text.rich(
              TextSpan(
                children: [
                  if (hargaAsli != null)
                    TextSpan(
                      text: formatRupiah(hargaAsli!),
                      style: text.bodySmall?.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  TextSpan(
                    text:
                        '${hargaAsli == null ? '' : '  '}'
                        '${formatRupiah(biayaJasa)}',
                  ),
                ],
              ),
              style: angka,
            ),
          ),
          if (biayaKunjungan > 0)
            baris(
              'Biaya kunjungan',
              Text(formatRupiah(biayaKunjungan), style: angka),
            ),
          baris(
            'Estimasi suku cadang (oli & filter)',
            Text(formatRupiah(sukuCadang), style: angka),
          ),
          Divider(color: p.border, height: AppSpace.md),
          Row(
            children: [
              Expanded(child: Text('Total estimasi', style: text.titleSmall)),
              Text(
                formatRupiah(total),
                style: text.titleLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Dibayar langsung ke dealer, bukan lewat MontirGo.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Satu pilihan radio berbentuk kartu.
class _Pilihan extends StatelessWidget {
  const _Pilihan({
    required this.judul,
    required this.isi,
    required this.dipilih,
    required this.onTap,
    this.nilai,
    this.chip,
  });

  final String judul;
  final String isi;
  final String? nilai;
  final String? chip;
  final bool dipilih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: dipilih,
      button: true,
      child: AppCard(
        isActive: dipilih,
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              dipilih ? AppIconsFill.radioButton : AppIcons.circle,
              size: 22,
              color: dipilih ? p.brand : p.textSecondary,
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul, style: text.titleSmall),
                  Text(isi, style: text.bodySmall),
                  if (nilai != null)
                    Text(
                      nilai!,
                      style: text.titleSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
            if (chip != null) ...[
              const SizedBox(width: AppSpace.xs),
              StatusChip(label: chip!, tone: ChipTone.success),
            ],
          ],
        ),
      ),
    );
  }
}
