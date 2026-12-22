import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../models/order.dart';
import '../screens/customer/derek/pesan_derek_screen.dart';
import '../screens/customer/layar_pesanan.dart';
import '../services/order_service.dart';

/// Setelah pelanggan setuju diderek: tombol memesan dereknya, atau melihat
/// pesanan derek yang sudah dibuat. Dengan ini pelanggan yang keluar di tengah
/// jalan tetap bisa melanjutkan dari pesanan montirnya.
class KartuLanjutDerek extends StatefulWidget {
  const KartuLanjutDerek({
    super.key,
    required this.order,
    this.gantiLayar = false,
  });

  /// Order montir yang dereknya sudah disetujui.
  final Order order;

  /// True di layar yang berpindah sendiri saat status berubah (Lacak), supaya
  /// perpindahannya tidak menimpa layar derek di atasnya.
  final bool gantiLayar;

  @override
  State<KartuLanjutDerek> createState() => _KartuLanjutDerekState();
}

class _KartuLanjutDerekState extends State<KartuLanjutDerek> {
  Order? _derek;
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      _derek = await context.read<OrderService>().derekLanjutan(
        widget.order.id,
      );
    } catch (_) {
      // Tanpa jaringan, tombol memesan tetap tampil.
    }
    if (mounted) setState(() => _memuat = false);
  }

  Future<void> _buka() async {
    final derek = _derek;
    final o = widget.order;
    final rute = MaterialPageRoute<void>(
      builder: (_) => derek != null
          ? layarPesanan(derek)
          : PesanDerekScreen(
              lokasi: o.titikJemput,
              alamat: o.pickupAddress,
              lama: o,
            ),
    );
    final nav = Navigator.of(context);
    if (widget.gantiLayar) {
      await nav.pushReplacement(rute);
    } else {
      await nav.push(rute);
      await _muat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final sudah = _derek != null;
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
          Text(
            sudah ? 'Derek sudah dipesan' : 'Langkah berikutnya: pesan derek',
            style: text.titleSmall,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            'Tujuan saran montir: '
            '${widget.order.saranDerek?.alamatTujuan ?? 'titik di peta'}',
            style: text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpace.touchTarget),
            ),
            onPressed: _memuat ? null : _buka,
            icon: const Icon(AppIcons.truck),
            label: Text(sudah ? 'Lihat Pesanan Derek' : 'Pesan Derek'),
          ),
        ],
      ),
    );
  }
}
