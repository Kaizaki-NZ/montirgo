import 'package:flutter/material.dart';

import 'colors.dart';

/// Ukuran ruang & radius dari DESIGN.md (`spacing`, `rounded`).
class AppSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 48;
  static const double pageMargin = 16;
  static const double touchTarget = 48;
  static const double buttonHeight = 52;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 12; // tombol, input, tile ikon
  static const double lg = 16; // kartu
  static const double xl = 24; // bottom sheet (sudut atas)
}

/// Nama keluarga font. File TTF-nya dibundel di assets/fonts (lihat pubspec).
/// Selama file belum ada, Flutter memakai font bawaan sebagai cadangan.
const String kFontSans = 'PlusJakartaSans';
const String kFontMono = 'RedHatMono';

/// Membuat ThemeData dari satu palet. Dipanggil dua kali: terang dan gelap.
ThemeData buildTheme(AppPalette p, Brightness brightness) {
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.brand,
    onSecondary: p.onPrimary,
    error: p.danger,
    onError: p.onPrimary,
    surface: p.surface,
    onSurface: p.textPrimary,
    onSurfaceVariant: p.textSecondary,
    outline: p.border,
    outlineVariant: p.border,
  );

  TextStyle gaya(double size, FontWeight weight, double height,
      {Color? color, double letterSpacing = 0}) {
    return TextStyle(
      fontFamily: kFontSans,
      fontSize: size,
      fontWeight: weight,
      height: height / size,
      letterSpacing: letterSpacing,
      color: color ?? p.textPrimary,
    );
  }

  final textTheme = TextTheme(
    // Display: angka besar (total, pendapatan).
    displaySmall: gaya(28, FontWeight.w700, 36, color: p.navy, letterSpacing: -0.25),
    // Headline: judul layar & sheet.
    headlineSmall: gaya(20, FontWeight.w700, 28, color: p.navy, letterSpacing: -0.15),
    // Judul app bar.
    titleLarge: gaya(18, FontWeight.w700, 24, color: p.navy),
    // Title: judul kartu, nama montir/kendaraan.
    titleMedium: gaya(16, FontWeight.w600, 22, color: p.navy),
    titleSmall: gaya(14, FontWeight.w600, 20, color: p.navy),
    // Input 16 supaya HP tidak memperbesar layar saat mengetik.
    bodyLarge: gaya(16, FontWeight.w400, 24),
    bodyMedium: gaya(14, FontWeight.w400, 21),
    // Caption: batas bawah 12 sp.
    bodySmall: gaya(12, FontWeight.w500, 16, color: p.textSecondary),
    labelLarge: gaya(16, FontWeight.w600, 24),
    labelMedium: gaya(13, FontWeight.w600, 18, color: p.navy),
    labelSmall: gaya(12, FontWeight.w600, 16),
  );

  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md));
  const buttonSize = Size(double.infinity, AppSpace.buttonHeight);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    fontFamily: kFontSans,
    textTheme: textTheme,
    scaffoldBackgroundColor: p.background,
    appBarTheme: AppBarTheme(
      backgroundColor: p.surface,
      foregroundColor: p.navy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      // DESIGN.md: judul app bar headline-sm navy.
      titleTextStyle: textTheme.headlineSmall,
      shape: Border(bottom: BorderSide(color: p.border)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        disabledBackgroundColor: p.border,
        disabledForegroundColor: p.textSecondary,
        minimumSize: buttonSize,
        shape: buttonShape,
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.navy,
        backgroundColor: p.surface,
        minimumSize: buttonSize,
        shape: buttonShape,
        side: BorderSide(color: p.border),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primary,
        minimumSize: const Size(AppSpace.touchTarget, AppSpace.touchTarget),
        textStyle: textTheme.labelMedium,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: p.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 14),
      hintStyle: textTheme.bodyLarge?.copyWith(color: p.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: p.brand, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: p.danger),
      ),
    ),
    // Switch memakai oranye brand, bukan hijau (MASTER.md bagian 9).
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.onPrimary : p.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.brand : p.border,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.brandTint,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => textTheme.bodySmall!.copyWith(
          color: states.contains(WidgetState.selected) ? p.brand : p.textSecondary,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected) ? p.brand : p.textSecondary,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.navy,
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: p.surface),
      actionTextColor: p.brandBorder,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
  );
}

final ThemeData lightTheme = buildTheme(AppPalette.light, Brightness.light);
final ThemeData darkTheme = buildTheme(AppPalette.dark, Brightness.dark);
