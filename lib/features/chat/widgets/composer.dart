import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
    required this.onChanged,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController input;
  final FocusNode focusNode;
  final bool sending;
  final bool canSend;
  final String? saveIssue;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final focused = focusNode.hasFocus;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 6),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: focused ? AppColors.accent : AppColors.line,
                ),
                borderRadius: BorderRadius.circular(focused ? 20 : 26),
              ),
              // Saat fokus, tombol kirim turun ke bawah kolom sehingga area
              // ketik langsung luas tanpa menunggu beberapa baris teks.
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  AnimatedPadding(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.only(
                      right: focused ? 0 : 50,
                      bottom: focused ? 52 : 0,
                    ),
                    child: TextField(
                      controller: input,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 500,
                      enabled: !sending,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Tanya soal akademik…',
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(vertical: 11),
                      ),
                      onChanged: onChanged,
                      onSubmitted: (_) {
                        if (canSend && !sending) onSend();
                      },
                    ),
                  ),
                  // Ukuran tombol kirim tetap; posisinya yang berpindah.
                  SizedBox.square(
                    dimension: 44,
                    child: IconButton.filled(
                      tooltip: sending ? 'Hentikan jawaban' : 'Kirim pertanyaan',
                      onPressed: sending
                          ? onStop
                          : canSend
                          ? onSend
                          : null,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.surfaceTwo,
                        disabledForegroundColor: AppColors.inkFaint,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size.square(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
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
