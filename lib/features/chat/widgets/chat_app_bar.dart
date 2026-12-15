import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/floating_app_bar.dart';
import '../../../widgets/meurah_mark.dart';

/// Bilah atas mengambang: tombol riwayat, judul percakapan, dan aksi cepat.
class ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatAppBar({
    super.key,
    required this.title,
    this.titleLoading = false,
    required this.connectionIssue,
    required this.showNewConversation,
    required this.sending,
    required this.onOpenDrawer,
    required this.onReconnect,
    required this.onNewConversation,
    required this.onSearch,
    this.pillKey,
  });

  final String title;
  final bool connectionIssue;
  final bool showNewConversation;
  final bool sending;
  final VoidCallback onOpenDrawer;
  final VoidCallback onReconnect;
  final VoidCallback onNewConversation;

  /// Buka drawer dengan kolom pencarian terfokus (khusus home).
  final VoidCallback onSearch;

  /// Kunci pil header untuk diukur posisinya oleh halaman utama.
  final Key? pillKey;

  /// Judul percakapan sedang diambil; tampilkan kerangka, bukan "Meurah".
  final bool titleLoading;

  static const double barHeight = FloatingAppBar.barHeight;
  static const double topMargin = FloatingAppBar.topMargin;

  @override
  Size get preferredSize => const Size.fromHeight(barHeight + topMargin);

  @override
  Widget build(BuildContext context) {
    return FloatingAppBar(
      pillKey: pillKey,
      leading: IconButton(
        tooltip: 'Buka riwayat',
        onPressed: onOpenDrawer,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(44),
          foregroundColor: context.appColors.ink,
        ),
        icon: const Icon(LucideIcons.panelLeftOpen, size: 20),
      ),
      title: titleLoading && title.isEmpty
          ? const Align(
              alignment: Alignment.centerLeft,
              child: _TitleSkeleton(),
            )
          : title.isEmpty
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MeurahMark(size: 22),
                SizedBox(width: 8),
                Text(
                  'Meurah',
                  style: TextStyle(
                    fontFamily: 'GoogleSans',
                    fontSize: 18,
                    color: context.appColors.ink,
                  ),
                ),
              ],
            )
          : Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'GoogleSans',
                fontSize: 17.5,
                color: context.appColors.ink,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (connectionIssue)
            Tooltip(
              message: 'Layanan belum tersambung',
              child: IconButton(
                onPressed: onReconnect,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  foregroundColor: context.appColors.ink,
                ),
                icon: const Icon(LucideIcons.cloudOff, size: 20),
              ),
            ),
          // Pencarian hanya di home (judul masih kosong): sisi kanan
          // header kosong pada kondisi itu, diisi pintasan cari riwayat.
          if (title.isEmpty && !titleLoading)
            IconButton(
              tooltip: 'Cari percakapan',
              onPressed: onSearch,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(44),
                foregroundColor: context.appColors.ink,
              ),
              icon: const Icon(LucideIcons.search, size: 20),
            ),
          if (showNewConversation)
            IconButton(
              tooltip: 'Percakapan baru',
              onPressed: sending ? null : onNewConversation,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(44),
                foregroundColor: context.appColors.ink,
              ),
              icon: const Icon(LucideIcons.messageCirclePlus, size: 20),
            ),
        ],
      ),
    );
  }
}

/// Kerangka judul: lebar tetap supaya bilah tidak melompat saat judul tiba.
class _TitleSkeleton extends StatelessWidget {
  const _TitleSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Memuat judul percakapan',
    child: Container(
      width: 132,
      height: 14,
      decoration: BoxDecoration(
        color: context.appColors.line,
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}
