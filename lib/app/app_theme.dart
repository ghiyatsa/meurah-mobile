import 'package:flutter/material.dart';

/// Token warna aplikasi, disamakan dengan token web.
abstract final class AppColors {
  static const accent = Color(0xFF2563EB);
  static const ink = Color(0xFF111827);
  static const inkSoft = Color(0xFF4B5563);

  /// #646b76 = 5,8:1 di atas putih; abu terang #6B7280 hanya 4,4:1 dan gagal
  /// untuk teks sekunder. Nilai ini disamakan dengan token web.
  static const inkFaint = Color(0xFF646B76);
  static const line = Color(0xFFE5E7EB);
  static const surfaceTwo = Color(0xFFF4F4F5);
  static const danger = Color(0xFFB91C1C);
  static const dangerWash = Color(0xFFFEF2F2);
}

/// Tema terang aplikasi: latar putih, aksen biru, teks tinta.
ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.accent,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: AppColors.ink,
        error: AppColors.danger,
        outline: AppColors.line,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'GoogleSans',
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
    ),
    dividerColor: AppColors.line,
    inputDecorationTheme: const InputDecorationTheme(
      border: InputBorder.none,
      hintStyle: TextStyle(color: AppColors.inkFaint),
    ),
    // Pesan singkat mengambang di atas kolom tanya, bukan menempel polos
    // di tepi bawah layar.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        height: 1.4,
      ),
      elevation: 2,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 84),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
