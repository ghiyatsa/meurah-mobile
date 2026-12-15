import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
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
    this.showDisclaimer = false,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
  });

  final ChatMessage message;

  /// Pertanyaan yang memicu jawaban ini; dipakai tombol coba lagi.
  final String question;
  final bool showDisclaimer;
  final VoidCallback onRetry;
  final ValueChanged<String> onRate;
  final ValueChanged<String> onNotice;

  @override
  Widget build(BuildContext context) {
    if (message.isUser) return _userBubble(context);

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
                  style: TextStyle(color: context.appColors.inkFaint),
                ),
              ],
            )
          else if (message.error != null && message.content.isEmpty)
            ErrorBlock(error: message.error!, onRetry: onRetry)
          else if (isRefusal)
            _refusal(context)
          else if (message.content.isNotEmpty)
            ChatMarkdown(
              content: message.content,
              onLinkError: () => onNotice('Tautan tidak dapat dibuka.'),
            )
          else if (message.content.isEmpty && message.error == null)
            const SizedBox.shrink(),
          if (message.stopped)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Dihentikan — jawaban di atas belum lengkap.',
                style: TextStyle(
                  color: context.appColors.inkFaint,
                  fontSize: 12,
                ),
              ),
            ),
          if (message.error != null && message.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${message.error} Jawaban di atas mungkin belum lengkap.',
                style: TextStyle(
                  color: context.appColors.danger,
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
              message.content.isNotEmpty) ...[
            _MessageActions(
              content: message.content,
              messageId: message.messageId,
              feedback: message.feedback,
              onRate: onRate,
              onNotice: onNotice,
            ),
            if (showDisclaimer)
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Meurah dapat keliru — periksa kembali informasi penting.',
                  style: TextStyle(
                    color: context.appColors.inkFaint,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _userBubble(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            decoration: BoxDecoration(
              color: context.appColors.surfaceTwo,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: SelectableText(
              message.content,
              style: TextStyle(color: context.appColors.ink, height: 1.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _refusal(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.appColors.surfaceSoft,
      border: Border.all(color: context.appColors.line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.info, size: 18, color: context.appColors.inkFaint),
            SizedBox(width: 8),
            Text(
              'Tidak ditemukan di dokumen akademik',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SelectableText(
          message.content,
          style: TextStyle(height: 1.55, color: context.appColors.inkSoft),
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
}

class _MessageActions extends StatefulWidget {
  const _MessageActions({
    required this.content,
    required this.messageId,
    required this.feedback,
    required this.onRate,
    required this.onNotice,
  });

  final String content;
  final String? messageId;
  final String? feedback;
  final ValueChanged<String> onRate;
  final ValueChanged<String> onNotice;

  @override
  State<_MessageActions> createState() => _MessageActionsState();
}

class _MessageActionsState extends State<_MessageActions> {
  bool _copied = false;
  Timer? _copyTimer;

  @override
  void dispose() {
    _copyTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    unawaited(HapticFeedback.selectionClick());
    await Clipboard.setData(ClipboardData(text: widget.content));
    if (!mounted) return;
    _copyTimer?.cancel();
    setState(() => _copied = true);
    _copyTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = false);
    });
    widget.onNotice('Jawaban disalin.');
  }

  @override
  Widget build(BuildContext context) {
    const constraints = BoxConstraints.tightFor(width: 34, height: 34);
    final buttonStyle = IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Transform.translate(
        // Sejajarkan ikon pertama tepat di tepi kiri teks jawaban.
        offset: const Offset(-9, 0),
        child: Wrap(
          alignment: WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 0,
          runSpacing: 0,
          children: [
            IconButton(
              tooltip: 'Salin jawaban',
              onPressed: _copy,
              style: buttonStyle,
              constraints: constraints,
              icon: AnimatedSwitcher(
                duration: AppMotion.duration(context, AppMotion.small),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: Icon(
                  _copied ? LucideIcons.check : LucideIcons.copy,
                  key: ValueKey<bool>(_copied),
                  size: 16,
                  color: _copied
                      ? context.appColors.accent
                      : context.appColors.inkFaint,
                ),
              ),
            ),
            if (widget.messageId != null) ...[
              IconButton(
                tooltip: 'Jawaban berguna',
                onPressed: widget.feedback == null
                    ? () => widget.onRate('up')
                    : null,
                style: buttonStyle,
                constraints: constraints,
                icon: _WiggleIcon(
                  icon: LucideIcons.thumbsUp,
                  active: widget.feedback == 'up',
                  activeColor: context.appColors.accent,
                ),
              ),
              IconButton(
                tooltip: 'Jawaban kurang berguna',
                onPressed: widget.feedback == null
                    ? () => widget.onRate('down')
                    : null,
                style: buttonStyle,
                constraints: constraints,
                icon: _WiggleIcon(
                  icon: LucideIcons.thumbsDown,
                  active: widget.feedback == 'down',
                  activeColor: context.appColors.danger,
                ),
              ),
              if (widget.feedback != null)
                Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text(
                    'Terima kasih atas penilaiannya.',
                    style: TextStyle(
                      color: context.appColors.inkFaint,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WiggleIcon extends StatefulWidget {
  const _WiggleIcon({
    required this.icon,
    required this.active,
    required this.activeColor,
  });

  final IconData icon;
  final bool active;
  final Color activeColor;

  @override
  State<_WiggleIcon> createState() => _WiggleIconState();
}

class _WiggleIconState extends State<_WiggleIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  late final Animation<double> _rotation = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -0.28), weight: 20),
    TweenSequenceItem(tween: Tween(begin: -0.28, end: 0.24), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 0.24, end: -0.14), weight: 25),
    TweenSequenceItem(tween: Tween(begin: -0.14, end: 0), weight: 25),
  ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.24), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.24, end: 1.0), weight: 60),
  ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void didUpdateWidget(_WiggleIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      unawaited(_controller.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.rotate(
        angle: _rotation.value,
        child: Transform.scale(scale: _scale.value, child: child),
      ),
      child: Icon(
        widget.icon,
        size: 16,
        color: widget.active ? widget.activeColor : context.appColors.inkFaint,
      ),
    );
  }
}
