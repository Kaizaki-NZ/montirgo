import 'package:flutter/material.dart';

/// Token warna MontirGo, diambil dari DESIGN.md (frontmatter `colors`).
///
/// Widget TIDAK boleh menulis hex langsung. Ambil warna lewat
/// `AppPalette.of(context)` supaya otomatis ikut mode terang/gelap.
class AppPalette {
  const AppPalette({
    required this.primary,
    required this.primaryPressed,
    required this.onPrimary,
    required this.brand,
    required this.brandTint,
    required this.brandBorder,
    required this.navy,
    required this.navyTint,
    required this.danger,
    required this.dangerText,
    required this.dangerTint,
    required this.success,
    required this.successIcon,
    required this.successTint,
    required this.mapBlue,
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  /// Latar tombol utama (teks [onPrimary]). Kontras 5,18:1 di mode terang.
  final Color primary;
  final Color primaryPressed;
  final Color onPrimary;

  /// Ikon, switch, progress, tab aktif. Jangan jadi latar teks putih kecil.
  final Color brand;
  final Color brandTint;
  final Color brandBorder;

  /// Judul layar & kartu, header mitra.
  final Color navy;
  final Color navyTint;

  /// Darurat, bahaya, error.
  final Color danger;

  /// Teks merah kecil di atas [dangerTint]; [danger] kurang kontras di sana.
  final Color dangerText;
  final Color dangerTint;

  /// Teks status Selesai & pendapatan. [successIcon] hanya untuk ikon/titik.
  final Color success;
  final Color successIcon;
  final Color successTint;

  /// Titik lokasi pengguna di peta.
  final Color mapBlue;

  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;

  static const AppPalette light = AppPalette(
    primary: Color(0xFFC2410C),
    primaryPressed: Color(0xFF9A3412),
    onPrimary: Color(0xFFFFFFFF),
    brand: Color(0xFFEA580C),
    brandTint: Color(0xFFFFF7ED),
    brandBorder: Color(0xFFFDBA74),
    navy: Color(0xFF1B2A41),
    navyTint: Color(0xFFECF1FF),
    danger: Color(0xFFDC2626),
    dangerText: Color(0xFFC81E1E),
    dangerTint: Color(0xFFFFEDEA),
    success: Color(0xFF15803D),
    successIcon: Color(0xFF16A34A),
    successTint: Color(0xFFEAFBF0),
    mapBlue: Color(0xFF0078D7),
    background: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF1F5F9),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF5B6A80),
    border: Color(0xFFE2E8F0),
  );

  static const AppPalette dark = AppPalette(
    primary: Color(0xFFFB923C),
    primaryPressed: Color(0xFFF97316),
    onPrimary: Color(0xFF0F172A),
    brand: Color(0xFFF97316),
    brandTint: Color(0xFF1E293B),
    brandBorder: Color(0xFF9A3412),
    navy: Color(0xFFE2E8F0),
    navyTint: Color(0xFF334155),
    danger: Color(0xFFF87171),
    dangerText: Color(0xFFF87171),
    dangerTint: Color(0xFF3B1D1D),
    success: Color(0xFF4ADE80),
    successIcon: Color(0xFF4ADE80),
    successTint: Color(0xFF14321F),
    mapBlue: Color(0xFF60A5FA),
    background: Color(0xFF0F172A),
    surface: Color(0xFF1E293B),
    surfaceSubtle: Color(0xFF273449),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    border: Color(0xFF334155),
  );

  /// Palet yang sesuai dengan tema yang sedang aktif.
  static AppPalette of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light;
  }
}
