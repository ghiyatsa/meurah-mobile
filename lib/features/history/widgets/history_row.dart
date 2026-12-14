import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';

/// Satu baris riwayat: judul, sorotan aktif, dan tombol hapus.
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.item,
    required this.active,
    required this.disabled,
    required this.onOpen,
    required this.onDelete,
  });

  final ConversationSummary item;
  final bool active;
  final bool disabled;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: disabled ? null : onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? AppColors.ink : AppColors.inkSoft,
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus percakapan',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                color: AppColors.inkFaint,
                onPressed: onDelete,
                icon: const Icon(LucideIcons.trash2, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
