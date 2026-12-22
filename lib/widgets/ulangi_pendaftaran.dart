import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/pendaftaran_provider.dart';

/// Alat demo: mengembalikan akun contoh ke awal pendaftaran, supaya alur
/// pendaftaran dan verifikasi bisa diperagakan berulang kali.
Future<void> ulangiPendaftaranDemo(BuildContext context) async {
  final daftar = context.read<PendaftaranProvider>();
  final pesan = ScaffoldMessenger.of(context);
  final yakin = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ulangi pendaftaran?'),
      content: const Text(
        'Pengajuan, foto, dan hasil kuis akun contoh ini dihapus, lalu '
        'pendaftaran dimulai lagi dari langkah Dokumen.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Ulangi'),
        ),
      ],
    ),
  );
  if (yakin != true) return;
  final galat = await daftar.ulangiDemo();
  pesan.showSnackBar(
    SnackBar(content: Text(galat ?? 'Pendaftaran dimulai dari awal.')),
  );
}
