import 'package:flutter/material.dart';

/// Tombol utama: satu per layar, lebar penuh, tinggi 52.
/// Saat [isLoading], tombol nonaktif, ada spinner, dan label berganti
/// (mis. "Mencari…") supaya pengguna tahu sedang diproses.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final warnaTeks = Theme.of(context).colorScheme.onPrimary;

    final Widget isi;
    if (isLoading) {
      isi = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: warnaTeks),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(loadingLabel ?? label, overflow: TextOverflow.ellipsis),
          ),
        ],
      );
    } else if (icon != null) {
      isi = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          // Flexible: label panjang dipotong, bukan meluap, di layar sempit.
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      );
    } else {
      isi = Text(label);
    }

    final scheme = Theme.of(context).colorScheme;

    return FilledButton(
      // Saat memuat tombol nonaktif (onPressed null) tapi tetap oranye,
      // supaya tidak terlihat seperti tombol yang rusak.
      onPressed: isLoading ? null : onPressed,
      style: isLoading
          ? FilledButton.styleFrom(
              disabledBackgroundColor: scheme.primary,
              disabledForegroundColor: scheme.onPrimary,
            )
          : null,
      child: isi,
    );
  }
}
