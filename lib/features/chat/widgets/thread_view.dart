import 'package:flutter/material.dart';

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
    required this.onAsk,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
  });

  final ChatController chat;
  final ScrollController scroll;
  final ValueChanged<String> onAsk;
  final ValueChanged<String> onRetry;
  final void Function(ChatMessage message, String rating) onRate;
  final ValueChanged<String> onNotice;

  @override
  Widget build(BuildContext context) {
    final messages = chat.messages;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(animation),
          child: child,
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
              child: Welcome(sending: chat.sending, onExample: onAsk),
            )
          : KeyedSubtree(
              key: const ValueKey('thread'),
              child: ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final question = message.isUser
                      ? message.content
                      : index > 0
                      ? messages[index - 1].content
                      : '';
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: MessageView(
                        message: message,
                        question: question,
                        onRetry: () => onRetry(question),
                        onRate: (rating) => onRate(message, rating),
                        onNotice: onNotice,
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
