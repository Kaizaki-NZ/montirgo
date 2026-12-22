import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/order.dart';
import 'primary_button.dart';

/// Dua pilihan bayar: Tunai atau Digital (simulasi).
class PilihMetodeBayar extends StatelessWidget {
  const PilihMetodeBayar({
    super.key,
    required this.dipilih,
    required this.onPilih,
    required this.keteranganTunai,
    required this.keteranganDigital,
  });

  final PaymentMethod? dipilih;
  final ValueChanged<PaymentMethod> onPilih;
  final String keteranganTunai;
  final String keteranganDigital;

  /// Pilihan saat memesan. [mitra]: "montir" atau "mitra derek".
  PilihMetodeBayar.saatMemesan({
    super.key,
    required this.dipilih,
    required this.onPilih,
    required int estimasi,
    required String mitra,
  }) : keteranganTunai = 'Bayar langsung ke $mitra setelah pekerjaan selesai.',
       keteranganDigital =
           '${formatRupiah(estimasi)} ditahan aplikasi dulu, baru diteruskan '
           'ke $mitra setelah selesai. Simulasi, tanpa uang sungguhan.';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Pilihan(
          metode: PaymentMethod.cash,
          ikon: AppIcons.money,
          keterangan: keteranganTunai,
          dipilih: dipilih == PaymentMethod.cash,
          onTap: () => onPilih(PaymentMethod.cash),
        ),
        const SizedBox(height: AppSpace.xs),
        _Pilihan(
          metode: PaymentMethod.digital,
          ikon: AppIcons.creditCard,
          keterangan: keteranganDigital,
          dipilih: dipilih == PaymentMethod.digital,
          onTap: () => onPilih(PaymentMethod.digital),
        ),
      ],
    );
  }
}

class _Pilihan extends StatelessWidget {
  const _Pilihan({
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
    return Semantics(
      selected: dipilih,
      child: Material(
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
                const SizedBox(width: AppSpace.xs),
                Icon(
                  dipilih ? AppIconsFill.checkCircle : AppIcons.circle,
                  color: dipilih ? p.brand : p.border,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Langkah terakhir sebelum pesanan dikirim: pilih Tunai atau Digital.
/// Mengembalikan pilihannya, atau null bila lembar ditutup.
Future<PaymentMethod?> tampilkanSheetBayar(
  BuildContext context, {
  required String ringkasan,
  required int estimasi,
  required String mitra,
  required String labelKirim,
  required IconData ikon,
}) {
  return showModalBottomSheet<PaymentMethod>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SheetBayar(
      ringkasan: ringkasan,
      estimasi: estimasi,
      mitra: mitra,
      labelKirim: labelKirim,
      ikon: ikon,
    ),
  );
}

class _SheetBayar extends StatefulWidget {
  const _SheetBayar({
    required this.ringkasan,
    required this.estimasi,
    required this.mitra,
    required this.labelKirim,
    required this.ikon,
  });

  final String ringkasan;
  final int estimasi;
  final String mitra;
  final String labelKirim;
  final IconData ikon;

  @override
  State<_SheetBayar> createState() => _SheetBayarState();
}

class _SheetBayarState extends State<_SheetBayar> {
  PaymentMethod? _metode;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final metode = _metode;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.pageMargin,
          0,
          AppSpace.pageMargin,
          AppSpace.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mau bayar pakai apa?', style: text.headlineSmall),
            const SizedBox(height: AppSpace.xxs),
            Text(
              '${widget.ringkasan} • Estimasi ${formatRupiah(widget.estimasi)}',
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpace.md),
            PilihMetodeBayar.saatMemesan(
              dipilih: metode,
              onPilih: (m) => setState(() => _metode = m),
              estimasi: widget.estimasi,
              mitra: widget.mitra,
            ),
            const SizedBox(height: AppSpace.md),
            PrimaryButton(
              label: metode == PaymentMethod.digital
                  ? 'Bayar & ${widget.labelKirim}'
                  : widget.labelKirim,
              icon: widget.ikon,
              onPressed: metode == null
                  ? null
                  : () => Navigator.of(context).pop(metode),
            ),
          ],
        ),
      ),
    );
  }
}
