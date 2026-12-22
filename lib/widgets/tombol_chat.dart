import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../models/order.dart';
import '../providers/kabar_chat_provider.dart';
import '../screens/shared/chat_screen.dart';

/// Tombol chat di kartu mitra / pelanggan, dengan angka pesan belum dibaca.
/// Kosong bila order belum atau tidak lagi ditangani mitra.
class TombolChat extends StatelessWidget {
  const TombolChat({super.key, required this.order, required this.lawan});

  final Order order;

  /// Sebutan lawan bicara, mis. "montir" atau "pelanggan".
  final String lawan;

  @override
  Widget build(BuildContext context) {
    if (!order.bisaChat) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    final belum = context.watch<KabarChatProvider>().jumlah(order);
    return Badge.count(
      count: belum,
      isLabelVisible: belum > 0,
      backgroundColor: p.danger,
      textColor: p.surface,
      child: IconButton.outlined(
        tooltip: belum == 0
            ? 'Chat $lawan'
            : 'Chat $lawan, $belum pesan belum dibaca',
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppSpace.touchTarget),
        ),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ChatScreen(order: order)),
        ),
        icon: const Icon(AppIcons.chatCircleText),
      ),
    );
  }
}
