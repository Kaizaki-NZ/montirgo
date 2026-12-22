import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/teks_bayar.dart';
import '../core/theme.dart';
import '../models/order.dart';

/// Cara mitra menerima uangnya: Tunai dari pelanggan, atau dana Digital yang
/// sudah ditahan aplikasi. [teks] mengganti kalimat bawaannya.
class BarisBayarMitra extends StatelessWidget {
  const BarisBayarMitra({super.key, required this.order, this.teks});

  final Order order;
  final String? teks;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final digital = order.paymentMethod == PaymentMethod.digital;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          digital ? AppIcons.creditCard : AppIcons.money,
          size: 18,
          color: p.textSecondary,
        ),
        const SizedBox(width: AppSpace.xxs),
        Expanded(
          child: Text(
            teks ?? order.kalimatBayarMitra,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: p.textSecondary),
          ),
        ),
      ],
    );
  }
}
