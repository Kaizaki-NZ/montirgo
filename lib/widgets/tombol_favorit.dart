import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_icons.dart';
import '../core/colors.dart';
import '../core/theme.dart';
import '../providers/favorit_provider.dart';

/// Tombol hati untuk menyimpan mitra langganan (layar 14, 16, dan daftar
/// Mitra Favorit). Merah terisi = favorit.
class TombolFavorit extends StatelessWidget {
  const TombolFavorit({super.key, required this.mitraId, required this.nama});

  final String mitraId;
  final String nama;

  Future<void> _tekan(BuildContext context) async {
    final pesan = ScaffoldMessenger.of(context);
    final galat = await context.read<FavoritProvider>().ubah(mitraId);
    if (galat == null) return;
    pesan
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(galat)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final favorit = context.select<FavoritProvider, bool>(
      (f) => f.adalah(mitraId),
    );
    return IconButton(
      tooltip: favorit
          ? 'Hapus $nama dari favorit'
          : 'Simpan $nama sebagai favorit',
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppSpace.touchTarget),
      ),
      onPressed: () => _tekan(context),
      icon: Icon(
        favorit ? AppIconsFill.heart : AppIcons.heart,
        color: favorit ? p.danger : p.textSecondary,
      ),
    );
  }
}
