import 'package:flutter/material.dart';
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
      themeMode: ThemeMode.light,
      theme: buildAppTheme(),
      home: const ChatPage(),
    );
  }
}
