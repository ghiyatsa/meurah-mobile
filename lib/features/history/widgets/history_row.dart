import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';

/// Satu baris riwayat: judul, sorotan aktif, dan konfirmasi hapus inline.
class HistoryRow extends StatefulWidget {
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
  State<HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<HistoryRow> {
  bool _confirming = false;
  Timer? _autoCancel;

  @override
  void dispose() {
    _autoCancel?.cancel();
    super.dispose();
  }

  void _armConfirm() {
    unawaited(HapticFeedback.selectionClick());
    _autoCancel?.cancel();
    setState(() => _confirming = true);
    _autoCancel = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _confirming = false);
    });
  }

  void _cancelConfirm() {
    _autoCancel?.cancel();
    if (mounted) setState(() => _confirming = false);
  }

  void _confirmDelete() {
    _autoCancel?.cancel();
    if (mounted) setState(() => _confirming = false);
    unawaited(HapticFeedback.lightImpact());
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: widget.active ? context.appColors.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      elevation: widget.active ? 0.5 : 0,
      shadowColor: const Color(0x14101828),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: widget.disabled || _confirming ? null : widget.onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 2, 0),
          child: Row(
            children: [
              // Penanda pil vertikal ala Fluent / Microsoft pada item aktif.
              AnimatedContainer(
                duration: AppMotion.duration(context, AppMotion.micro),
                curve: AppMotion.enter,
                width: 3,
                height: widget.active ? 18 : 0,
                decoration: BoxDecoration(
                  color: context.appColors.accent,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.active
                        ? context.appColors.ink
                        : context.appColors.inkSoft,
                    fontSize: 13.5,
                    fontWeight: widget.active
                        ? FontWeight.w500
                        : FontWeight.w400,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.micro),
                child: _confirming
                    ? Row(
                        key: const ValueKey('confirm'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: _confirmDelete,
                            style: TextButton.styleFrom(
                              foregroundColor: context.appColors.danger,
                              minimumSize: const Size(48, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: const Text('Hapus'),
                          ),
                          TextButton(
                            onPressed: _cancelConfirm,
                            style: TextButton.styleFrom(
                              foregroundColor: context.appColors.inkSoft,
                              minimumSize: const Size(44, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            child: const Text('Batal'),
                          ),
                        ],
                      )
                    : IconButton(
                        key: const ValueKey('trash'),
                        tooltip: 'Hapus percakapan',
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(40, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: context.appColors.inkFaint,
                        ),
                        onPressed: widget.disabled ? null : _armConfirm,
                        icon: const Icon(LucideIcons.trash2, size: 17),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
