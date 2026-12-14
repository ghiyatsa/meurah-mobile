import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/meurah_mark.dart';

/// Kepala panel riwayat: tutup panel, nama aplikasi, dan tombol percakapan
/// baru.
class HistoryHeader extends StatelessWidget {
  const HistoryHeader({
    super.key,
    required this.sending,
    required this.onNewConversation,
  });

  final bool sending;
  final VoidCallback onNewConversation;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Tutup riwayat',
                onPressed: () => Navigator.pop(context),
                color: AppColors.inkSoft,
                icon: const Icon(LucideIcons.panelLeftClose, size: 20),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Navigator.pop(context);
                    onNewConversation();
                  },
                  child: const Padding(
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
                              fontSize: 20,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
          child: Material(
            color: AppColors.surfaceTwo,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: sending
                  ? null
                  : () {
                      Navigator.pop(context);
                      onNewConversation();
                    },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    _ComposeBadge(),
                    SizedBox(width: 10),
                    Text(
                      'Percakapan baru',
                      style: TextStyle(
                        color: AppColors.ink,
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
  Widget build(BuildContext context) => const Icon(
    LucideIcons.messageCirclePlus,
    size: 22,
    color: AppColors.accent,
  );
}
