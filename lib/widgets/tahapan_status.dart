import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../models/order.dart';

/// Empat tahap status pesanan (ALUR.md bagian 5): teks + ikon + warna. Label
/// tahap pertama mengikuti jenis layanan ("Diterima" / "Terjadwal").
class TahapanStatus extends StatelessWidget {
  const TahapanStatus({super.key, required this.order});

  final Order order;

  static const _urutan = [
    (OrderStatus.accepted, AppIcons.check),
    (OrderStatus.onTheWay, AppIcons.navigationArrow),
    (OrderStatus.inProgress, AppIcons.wrench),
    (OrderStatus.completed, AppIcons.flagCheckered),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final sekarang = _urutan.indexWhere((t) => t.$1 == order.status);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _urutan.length; i++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= sekarang ? p.brand : p.surfaceSubtle,
                    border: Border.all(
                      color: i <= sekarang ? p.brand : p.border,
                    ),
                  ),
                  child: Icon(
                    order.derek && _urutan[i].$1 == OrderStatus.inProgress
                        ? AppIcons.truck
                        : _urutan[i].$2,
                    size: 18,
                    color: i <= sekarang ? Colors.white : p.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(
                  _urutan[i].$1.labelUntuk(order.serviceType),
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(
                    color: i == sekarang ? p.navy : p.textSecondary,
                    fontWeight: i == sekarang ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
