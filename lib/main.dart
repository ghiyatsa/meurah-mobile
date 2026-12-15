import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app/app_theme.dart';
import 'features/chat/chat_page.dart';

/// Aplikasi Meurah: percakapan akademik dengan riwayat dan kuota.
void main() {
  LucideIcons.forceCompileTimeTreeShaking();
  runApp(const MeurahApp());
}

class MeurahApp extends StatelessWidget {
  const MeurahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meurah',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(brightness: Brightness.dark),
      builder: (context, child) {
        // Ikon status/navigasi mengikuti terang-gelapnya tema aktif.
        // Token warna dibaca widget dari ThemeExtension, jadi pergantian
        // brightness otomatis membangun ulang seluruh subtree.
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: child!,
        );
      },
      home: const ChatPage(),
    );
  }
}
