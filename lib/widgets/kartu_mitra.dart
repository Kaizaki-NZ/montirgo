import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/order.dart';
import 'tombol_chat.dart';

/// Mitra yang menangani pesanan: nama, tipe, rating, tombol chat & telepon.
class KartuMitraPesanan extends StatelessWidget {
  const KartuMitraPesanan({
    super.key,
    required this.order,
    this.denganTelepon = true,
  });

  final Order order;
  final bool denganTelepon;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final r = order.relasi;
    final nama = r.namaMitra ?? order.sebutanMitra;
    final hp = r.hpMitra;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: p.navyTint,
            foregroundColor: p.navy,
            child: Text(
              nama.isEmpty ? '?' : nama[0].toUpperCase(),
              style: text.titleMedium?.copyWith(color: p.navy),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nama, style: text.titleMedium),
                Row(
                  children: [
                    Text(
                      r.tipeMitra?.label ?? order.sebutanMitra,
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                    if (r.ratingMitra != null && r.ratingMitra! > 0) ...[
                      const SizedBox(width: AppSpace.xs),
                      Icon(AppIconsFill.star, size: 16, color: p.brand),
                      const SizedBox(width: 2),
                      Text(
                        formatRating(r.ratingMitra!),
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          TombolChat(order: order, lawan: order.sebutanMitra.toLowerCase()),
          if (order.bisaChat) const SizedBox(width: AppSpace.xs),
          if (hp != null && denganTelepon)
            IconButton.outlined(
              tooltip: 'Telepon ${order.sebutanMitra.toLowerCase()}',
              style: IconButton.styleFrom(
                fixedSize: const Size.square(AppSpace.touchTarget),
              ),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: hp)),
              icon: const Icon(AppIcons.phone),
            ),
        ],
      ),
    );
  }
}
