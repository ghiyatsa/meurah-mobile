import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../widgets/meurah_mark.dart';

/// Bilah atas: tombol riwayat, judul percakapan, dan aksi cepat.
class ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatAppBar({
    super.key,
    required this.title,
    required this.connectionIssue,
    required this.showNewConversation,
    required this.sending,
    required this.onOpenDrawer,
    required this.onReconnect,
    required this.onNewConversation,
  });

  final String title;
  final bool connectionIssue;
  final bool showNewConversation;
  final bool sending;
  final VoidCallback onOpenDrawer;
  final VoidCallback onReconnect;
  final VoidCallback onNewConversation;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leadingWidth: 48,
      titleSpacing: 2,
      leading: IconButton(
        tooltip: 'Buka riwayat',
        onPressed: onOpenDrawer,
        icon: const Icon(LucideIcons.panelLeftOpen, size: 20),
      ),
      title: title.isEmpty
          ? const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MeurahMark(size: 22),
                SizedBox(width: 8),
                Text(
                  'Meurah',
                  style: TextStyle(fontFamily: 'GoogleSans', fontSize: 18),
                ),
              ],
            )
          : Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'GoogleSans', fontSize: 18),
            ),
      actions: [
        if (connectionIssue)
          Tooltip(
            message: 'Layanan belum tersambung',
            child: IconButton(
              onPressed: onReconnect,
              icon: const Icon(LucideIcons.cloudOff, size: 20),
            ),
          ),
        if (showNewConversation)
          IconButton(
            tooltip: 'Percakapan baru',
            onPressed: sending ? null : onNewConversation,
            icon: const Icon(LucideIcons.messageCirclePlus, size: 20),
          ),
        const SizedBox(width: 8),
      ],
    );
  }
}