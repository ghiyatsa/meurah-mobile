import 'package:flutter/material.dart';

/// Token warna aplikasi per brightness, disamakan dengan token web.
///
/// Diakses lewat `context.appColors` — membaca extension ini mendaftarkan
/// widget ke Theme, sehingga ia dibangun ulang otomatis setiap kali
/// brightness sistem berubah (terang→gelap atau sebaliknya).
@immutable
class AppColorsTheme extends ThemeExtension<AppColorsTheme> {
  const AppColorsTheme({
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.line,
    required this.surfaceTwo,
    required this.surfaceSoft,
    required this.surface,
    required this.sidebar,
    required this.danger,
    required this.dangerWash,
    required this.dangerLine,
    required this.accentWash,
  });

  /// Aksen utama (tombol, tautan, logo).
  final Color accent;

  /// Aksen untuk teks tautan (web: --color-accent-ink).
  final Color accentInk;

  /// Teks/ikon di atas latar aksen.
  final Color onAccent;

  /// Teks utama.
  final Color ink;

  /// Teks sekunder.
  final Color inkSoft;

  /// #646b76 = 5,8:1 di atas putih; abu terang #6B7280 hanya 4,4:1 dan
  /// gagal untuk teks sekunder. Nilai terang disamakan dengan token web.
  final Color inkFaint;

  /// Garis batas halus.
  final Color line;

  /// Permukaan kedua (gelembung pengguna, area nonaktif).
  final Color surfaceTwo;

  /// Permukaan lembut (blok kode, kilau kerangka).
  final Color surfaceSoft;

  /// Permukaan utama: latar layar, kartu, pil, dan lembar.
  final Color surface;

  /// Latar panel riwayat, sama dengan `--color-sidebar` di web. Baris
  /// aktif memakai [surface] di atasnya supaya sorotannya terlihat.
  final Color sidebar;

  /// Merah galat/kritis.
  final Color danger;

  /// Latar lembut untuk pesan galat.
  final Color dangerWash;

  /// Garis batas galat.
  final Color dangerLine;

  /// Latar biru lembut (kartu pembaruan opsional).
  final Color accentWash;

  static const light = AppColorsTheme(
    accent: Color(0xFF2563EB),
    accentInk: Color(0xFF1D4ED8),
    onAccent: Color(0xFFFFFFFF),
    ink: Color(0xFF111827),
    inkSoft: Color(0xFF4B5563),
    inkFaint: Color(0xFF646B76),
    line: Color(0xFFE5E7EB),
    surfaceTwo: Color(0xFFF4F4F5),
    surfaceSoft: Color(0xFFF9FAFB),
    surface: Color(0xFFFFFFFF),
    sidebar: Color(0xFFF8F8F7),
    danger: Color(0xFFB91C1C),
    dangerWash: Color(0xFFFEF2F2),
    dangerLine: Color(0xFFFECACA),
    accentWash: Color(0xFFEFF6FF),
  );

  // Dark mode Matte Charcoal (zinc): permukaan hitam dof netral
  // tanpa rona biru; aksen biru Meurah dipertahankan. Bukan hitam
  // murni (#000) agar transisi abu di layar OLED tidak smearing dan
  // hierarki sidebar (lebih gelap) vs permukaan tetap terlihat.
  static const dark = AppColorsTheme(
    accent: Color(0xFF60A5FA),
    accentInk: Color(0xFF93C5FD),
    onAccent: Color(0xFF09090B),
    ink: Color(0xFFF4F4F5),
    inkSoft: Color(0xFFA1A1AA),
    inkFaint: Color(0xFF83838C),
    line: Color(0xFF27272A),
    surfaceTwo: Color(0xFF1C1C1F),
    surfaceSoft: Color(0xFF18181B),
    surface: Color(0xFF111113),
    sidebar: Color(0xFF0A0A0B),
    danger: Color(0xFFF87171),
    dangerWash: Color(0xFF2E1418),
    dangerLine: Color(0xFF7F1D1D),
    accentWash: Color(0xFF1B2432),
  );

  @override
  AppColorsTheme copyWith({
    Color? accent,
    Color? accentInk,
    Color? onAccent,
    Color? ink,
    Color? inkSoft,
    Color? inkFaint,
    Color? line,
    Color? surfaceTwo,
    Color? surfaceSoft,
    Color? surface,
    Color? sidebar,
    Color? danger,
    Color? dangerWash,
    Color? dangerLine,
    Color? accentWash,
  }) {
    return AppColorsTheme(
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      onAccent: onAccent ?? this.onAccent,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      inkFaint: inkFaint ?? this.inkFaint,
      line: line ?? this.line,
      surfaceTwo: surfaceTwo ?? this.surfaceTwo,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      surface: surface ?? this.surface,
      sidebar: sidebar ?? this.sidebar,
      danger: danger ?? this.danger,
      dangerWash: dangerWash ?? this.dangerWash,
      dangerLine: dangerLine ?? this.dangerLine,
      accentWash: accentWash ?? this.accentWash,
    );
  }

  @override
  AppColorsTheme lerp(AppColorsTheme? other, double t) {
    if (other == null) return this;
    Color mixed(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColorsTheme(
      accent: mixed(accent, other.accent),
      accentInk: mixed(accentInk, other.accentInk),
      onAccent: mixed(onAccent, other.onAccent),
      ink: mixed(ink, other.ink),
      inkSoft: mixed(inkSoft, other.inkSoft),
      inkFaint: mixed(inkFaint, other.inkFaint),
      line: mixed(line, other.line),
      surfaceTwo: mixed(surfaceTwo, other.surfaceTwo),
      surfaceSoft: mixed(surfaceSoft, other.surfaceSoft),
      surface: mixed(surface, other.surface),
      sidebar: mixed(sidebar, other.sidebar),
      danger: mixed(danger, other.danger),
      dangerWash: mixed(dangerWash, other.dangerWash),
      dangerLine: mixed(dangerLine, other.dangerLine),
      accentWash: mixed(accentWash, other.accentWash),
    );
  }
}

/// Akses token warna dari konteks.
extension AppColorsContext on BuildContext {
  AppColorsTheme get appColors =>
      Theme.of(this).extension<AppColorsTheme>() ?? AppColorsTheme.light;
}

/// Tema aplikasi per brightness: terang identik seperti sebelumnya,
/// gelap memakai palet Matte Charcoal (hitam dof netral).
ThemeData buildAppTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final palette = dark ? AppColorsTheme.dark : AppColorsTheme.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColorsTheme.light.accent,
        brightness: brightness,
      ).copyWith(
        primary: palette.accent,
        onPrimary: palette.onAccent,
        surface: palette.surface,
        onSurface: palette.ink,
        error: palette.danger,
        outline: palette.line,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'GoogleSans',
  );
  return base.copyWith(
    extensions: [palette],
    scaffoldBackgroundColor: scheme.surface,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()},
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
    ),
    dividerColor: scheme.outline,
    inputDecorationTheme: InputDecorationTheme(
      border: InputBorder.none,
      hintStyle: TextStyle(color: palette.inkFaint),
    ),
    // Pesan singkat mengambang di atas kolom tanya, bukan menempel polos
    // di tepi bawah layar.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark
          ? AppColorsTheme.dark.surfaceTwo
          : AppColorsTheme.light.ink,
      contentTextStyle: TextStyle(
        color: dark ? AppColorsTheme.dark.ink : Colors.white,
        fontSize: 13,
        height: 1.4,
      ),
      elevation: 2,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 84),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
