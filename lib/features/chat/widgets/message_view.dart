import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../markdown_answer.dart';
import '../../../meurah_api.dart';
import '../../../widgets/meurah_mark.dart';
import 'error_block.dart';

/// Satu gelembung percakapan: pertanyaan pengguna atau jawaban asisten.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.message,
    required this.question,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
  });

  final ChatMessage message;

  /// Pertanyaan yang memicu jawaban ini; dipakai tombol coba lagi.
  final String question;
  final VoidCallback onRetry;
  final ValueChanged<String> onRate;
  final ValueChanged<String> onNotice;

  @override
  Widget build(BuildContext context) {
    if (message.isUser) return _userBubble();

    final isRefusal = message.grounded == false && message.error == null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message.streaming && message.content.isEmpty)
            Row(
              children: [
                const BreathingMark(size: 18),
                const SizedBox(width: 10),
                Text(
                  message.searching
                      ? 'Menelusuri dokumen akademik…'
                      : 'Menyusun jawaban…',
                  style: const TextStyle(color: AppColors.inkFaint),
                ),
              ],
            )
          else if (message.error != null && message.content.isEmpty)
            ErrorBlock(error: message.error!, onRetry: onRetry)
          else if (isRefusal)
            _refusal()
          else if (message.content.isNotEmpty)
            ChatMarkdown(
              content: message.content,
              onLinkError: () => onNotice('Tautan tidak dapat dibuka.'),
            )
          else if (message.content.isEmpty && message.error == null)
            const SizedBox.shrink(),
          if (message.stopped)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Dihentikan — jawaban di atas belum lengkap.',
                style: TextStyle(color: AppColors.inkFaint, fontSize: 12),
              ),
            ),
          if (message.error != null && message.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${message.error} Jawaban di atas mungkin belum lengkap.',
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          if (!message.streaming &&
              message.error != null &&
              message.content.isNotEmpty)
            _retryButton(),
          if (!message.streaming && message.stopped) _retryButton(),
          if (!message.streaming &&
              message.error == null &&
              !message.stopped &&
              message.content.isNotEmpty)
            _actions(),
        ],
      ),
    );
  }

  Widget _userBubble() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            decoration: const BoxDecoration(
              color: AppColors.surfaceTwo,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: SelectableText(
              message.content,
              style: const TextStyle(color: AppColors.ink, height: 1.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _refusal() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF9FAFB),
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(LucideIcons.info, size: 18, color: AppColors.inkFaint),
            SizedBox(width: 8),
            Text(
              'Tidak ditemukan di dokumen akademik',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          message.content,
          style: const TextStyle(height: 1.55, color: AppColors.inkSoft),
        ),
      ],
    ),
  );

  Widget _retryButton() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onRetry,
      icon: const Icon(LucideIcons.refreshCw),
      label: const Text('Coba lagi'),
    ),
  );

  Widget _actions() {
    final buttonStyle = IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: Size.zero,
      padding: EdgeInsets.zero,
    );
    const constraints = BoxConstraints.tightFor(width: 32, height: 32);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 4,
        children: [
          IconButton(
            tooltip: 'Salin jawaban',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: message.content));
              onNotice('Jawaban disalin.');
            },
            icon: const Icon(LucideIcons.copy, size: 15),
            color: AppColors.inkFaint,
            padding: EdgeInsets.zero,
            constraints: constraints,
            style: buttonStyle,
          ),
          if (message.messageId != null) ...[
            IconButton(
              tooltip: 'Jawaban berguna',
              onPressed: message.feedback == null ? () => onRate('up') : null,
              color: message.feedback == 'up'
                  ? AppColors.accent
                  : AppColors.inkFaint,
              icon: const Icon(LucideIcons.thumbsUp, size: 15),
              padding: EdgeInsets.zero,
              constraints: constraints,
              style: buttonStyle,
            ),
            IconButton(
              tooltip: 'Jawaban kurang berguna',
              onPressed: message.feedback == null ? () => onRate('down') : null,
              color: message.feedback == 'down'
                  ? AppColors.danger
                  : AppColors.inkFaint,
              icon: const Icon(LucideIcons.thumbsDown, size: 15),
              padding: EdgeInsets.zero,
              constraints: constraints,
              style: buttonStyle,
            ),
            if (message.feedback != null)
              const Text(
                'Terima kasih atas penilaiannya.',
                style: TextStyle(color: AppColors.inkFaint, fontSize: 11),
              ),
          ],
        ],
      ),
    );
  }
}
