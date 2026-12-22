import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_icons.dart';
import '../core/theme.dart';

/// Untuk tes: pengganti kamera/galeri. Null = kamera sungguhan.
@visibleForTesting
Future<Uint8List?> Function()? sumberFotoUji;

/// Menanyakan sumber foto (kamera / galeri), lalu mengambil foto yang sudah
/// dikompres di HP: lebar maks. 1280 px, kualitas 70 (desain teknis 3.6).
/// Null bila dibatalkan atau gagal (pesan gagal ditampilkan sebagai SnackBar).
Future<Uint8List?> ambilFoto(BuildContext context) async {
  final uji = sumberFotoUji;
  if (uji != null) return uji();
  final sumber = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(AppIcons.camera),
            title: const Text('Ambil dengan Kamera'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(AppIcons.image),
            title: const Text('Pilih dari Galeri'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
      ),
    ),
  );
  if (sumber == null) return null;
  try {
    final berkas = await ImagePicker().pickImage(
      source: sumber,
      maxWidth: 1280,
      imageQuality: 70,
    );
    return berkas == null ? null : await berkas.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Foto belum bisa diambil. Izinkan akses kamera/galeri, lalu coba lagi.',
          ),
        ),
      );
    }
    return null;
  }
}
