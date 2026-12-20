import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/colors.dart';
import '../providers/auth_provider.dart';

/// Keluar dari akun. Aksi berbahaya selalu lewat dialog konfirmasi (ALUR.md 6).
Future<void> konfirmasiKeluar(BuildContext context) async {
  final p = AppPalette.of(context);
  final yakin = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Keluar dari akun?'),
      content: const Text('Kamu perlu masuk lagi untuk memesan atau menerima order.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: p.danger),
          child: const Text('Keluar'),
        ),
      ],
    ),
  );
  if (yakin != true || !context.mounted) return;

  // Tutup layar yang ditumpuk di atas AuthGate, lalu AuthGate menampilkan Masuk.
  Navigator.of(context).popUntil((route) => route.isFirst);
  await context.read<AuthProvider>().keluar();
}
