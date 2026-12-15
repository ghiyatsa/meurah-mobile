import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';

/// Kolom tanya dengan tombol kirim yang berpindah saat fokus.
class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.input,
    required this.focusNode,
    required this.sending,
    required this.canSend,
    required this.saveIssue,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController input;
  final FocusNode focusNode;
  final bool sending;
  final bool canSend;
  final String? saveIssue;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final focused = focusNode.hasFocus;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (saveIssue != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  saveIssue!,
                  style: TextStyle(
                    color: context.appColors.danger,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          AnimatedSize(
            duration: AppMotion.duration(context, AppMotion.small),
            curve: AppMotion.enter,
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: AppMotion.duration(context, AppMotion.small),
              curve: AppMotion.enter,
              padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
              decoration: BoxDecoration(
                color: context.appColors.surface.withValues(alpha: 0.88),
                border: Border.all(
                  color: focused
                      ? Color.lerp(
                          context.appColors.accent,
                          context.appColors.surface,
                          0.45,
                        )!
                      : context.appColors.line,
                ),
                borderRadius: BorderRadius.circular(focused ? 20 : 28),
                boxShadow: focused
                    ? [
                        BoxShadow(
                          color: context.appColors.accent.withValues(
                            alpha: 0.12,
                          ),
                          blurRadius: 0,
                          spreadRadius: 3,
                        ),
                        BoxShadow(
                          color: context.appColors.ink.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : const [
                        BoxShadow(
                          color: Color(0x14101828),
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              // Saat fokus, tombol kirim turun ke bawah kolom sehingga area
              // ketik langsung luas tanpa menunggu beberapa baris teks.
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  AnimatedPadding(
                    duration: AppMotion.duration(context, AppMotion.small),
                    curve: AppMotion.enter,
                    padding: EdgeInsets.only(
                      right: focused ? 0 : 50,
                      bottom: focused ? 52 : 0,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextField(
                          controller: input,
                          focusNode: focusNode,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: sending
                                ? 'Meurah sedang menjawab…'
                                : 'Tanya soal akademik…',
                            counterText: '',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                          ),
                          onSubmitted: (_) {
                            if (canSend && !sending) onSend();
                          },
                        ),
                      ),
                    ),
                  ),
                  // Ukuran tombol kirim tetap; posisinya yang berpindah.
                  SizedBox.square(
                    dimension: 44,
                    child: IconButton.filled(
                      tooltip: sending
                          ? 'Hentikan jawaban'
                          : 'Kirim pertanyaan',
                      onPressed: sending
                          ? onStop
                          : canSend
                          ? onSend
                          : null,
                      style: IconButton.styleFrom(
                        // Saat menjawab, tombol berhenti memakai tinta gelap:
                        // satu warna tegas yang berbeda dari aksen kirim.
                        backgroundColor: sending
                            ? context.appColors.ink
                            : context.appColors.accent,
                        foregroundColor: context.appColors.onAccent,
                        disabledBackgroundColor: context.appColors.surfaceTwo,
                        disabledForegroundColor: context.appColors.inkFaint,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size.square(44),
                        shape: RoundedRectangleBorder(
                          // Konsentris dengan wadah: 28-6=22 (pil penuh) saat
                          // diam, 20-6=14 saat fokus.
                          borderRadius: BorderRadius.circular(
                            focused ? 14 : 22,
                          ),
                        ),
                      ),
                      icon: AnimatedSwitcher(
                        duration: AppMotion.duration(context, AppMotion.micro),
                        switchInCurve: AppMotion.enter,
                        switchOutCurve: AppMotion.exit,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Icon(
                          sending ? LucideIcons.square : LucideIcons.arrowUp,
                          size: 20,
                          key: ValueKey<bool>(sending),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
