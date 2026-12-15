import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/meurah_mark.dart';

/// Kepala panel riwayat: tutup panel, logo aplikasi, tombol pengaturan
/// di ujung kanan (sejajar logo), dan tombol percakapan baru.
class HistoryHeader extends StatelessWidget {
  const HistoryHeader({
    super.key,
    required this.sending,
    required this.onNewConversation,
    required this.onSettings,
  });

  final bool sending;
  final VoidCallback onNewConversation;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Tutup riwayat',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(44),
                    foregroundColor: context.appColors.inkSoft,
                  ),
                  icon: const Icon(LucideIcons.panelLeftClose, size: 20),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Navigator.pop(context);
                      onNewConversation();
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          MeurahMark(size: 22),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Meurah',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'GoogleSans',
                                fontSize: 18,
                                color: context.appColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Pengaturan',
                  onPressed: onSettings,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(44),
                    foregroundColor: context.appColors.inkSoft,
                  ),
                  icon: const Icon(LucideIcons.settings, size: 20),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
          child: Material(
            color: context.appColors.surfaceTwo,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: sending
                  ? null
                  : () {
                      Navigator.pop(context);
                      onNewConversation();
                    },
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    _ComposeBadge(),
                    SizedBox(width: 10),
                    Text(
                      'Percakapan baru',
                      style: TextStyle(
                        color: context.appColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ComposeBadge extends StatelessWidget {
  const _ComposeBadge();

  @override
  Widget build(BuildContext context) => Icon(
    LucideIcons.messageCirclePlus,
    size: 22,
    color: context.appColors.accent,
  );
}
