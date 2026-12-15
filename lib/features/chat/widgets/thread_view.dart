import 'package:flutter/material.dart';

import '../../../app/app_motion.dart';
import '../../../meurah_api.dart';
import '../chat_controller.dart';
import 'conversation_skeleton.dart';
import 'message_view.dart';
import 'welcome.dart';

/// Isi percakapan: layar muka atau daftar pesan, dengan silang-pudar ringan
/// saat pertanyaan pertama menggantikannya.
class ThreadView extends StatelessWidget {
  const ThreadView({
    super.key,
    required this.chat,
    required this.scroll,
    this.headerBottomInset = 0,
    this.bottomInset = 0,
    required this.composerFocus,
    required this.onAsk,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
  });

  /// Jarak seragam antara tepi konten dan elemen mengambang (header di
  /// atas, kolom input di bawah) agar simetris di kedua sisi.
  static const double edgeGap = 20;

  final ChatController chat;
  final ScrollController scroll;

  /// Jarak dari tepi atas layar ke tepi bawah pill header.
  final double headerBottomInset;

  /// Tinggi kolom input terukur (termasuk saat fokus/multiline).
  final double bottomInset;

  /// Fokus kolom input: contoh pertanyaan di layar muka hanya tampil
  /// saat kolom input fokus.
  final FocusNode composerFocus;
  final ValueChanged<String> onAsk;
  final ValueChanged<String> onRetry;
  final void Function(ChatMessage message, String rating) onRate;
  final ValueChanged<String> onNotice;

  @override
  Widget build(BuildContext context) {
    final messages = chat.messages;
    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.riseDuration),
      switchInCurve: AppMotion.riseIn,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(animation),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.985, end: 1).animate(animation),
            child: child,
          ),
        ),
      ),
      child: chat.opening
          ? const KeyedSubtree(
              key: ValueKey('opening'),
              child: ConversationSkeleton(),
            )
          : messages.isEmpty
          ? KeyedSubtree(
              key: const ValueKey('welcome'),
              child: Padding(
                // Bawah: padding bawah internal Welcome (20) diganti
                // tinggi input terukur + edgeGap yang sama dengan thread.
                padding: EdgeInsets.only(
                  top: headerBottomInset,
                  bottom: bottomInset + edgeGap - 20,
                ),
                child: Welcome(
                  sending: chat.sending,
                  onExample: onAsk,
                  composerFocus: composerFocus,
                ),
              ),
            )
          : KeyedSubtree(
              key: const ValueKey('thread'),
              child: ListView.builder(
                controller: scroll,
                // Ruang bawah (~96px) agar pesan terakhir tidak tertutup
                // composer yang mengambang di atasnya.
                // Jarak tepi simetris: elemen pertama [edgeGap] di bawah
                // pill header, elemen terakhir [edgeGap] di atas kolom
                // input — tingginya terukur, jadi tidak tertutup saat
                // input fokus atau bertambah baris.
                padding: EdgeInsets.fromLTRB(
                  20,
                  headerBottomInset + edgeGap,
                  20,
                  bottomInset + edgeGap,
                ),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final question = message.isUser
                      ? message.content
                      : index > 0
                      ? messages[index - 1].content
                      : '';
                  final answer = !message.isUser || index + 1 >= messages.length
                      ? null
                      : messages[index + 1];
                  final promptFailed =
                      message.isUser &&
                      answer != null &&
                      answer.error != null &&
                      answer.content.isEmpty &&
                      !answer.streaming;
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: MessageView(
                        message: message,
                        question: question,
                        showDisclaimer:
                            !message.isUser && index == messages.length - 1,
                        onRetry: () => onRetry(question),
                        onRate: (rating) => onRate(message, rating),
                        onNotice: onNotice,
                        promptFailed: promptFailed,
                        onPromptRetry: promptFailed
                            ? () => onRetry(message.content)
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
