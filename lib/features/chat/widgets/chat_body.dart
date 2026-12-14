import 'package:flutter/material.dart';

import '../../../meurah_api.dart';
import '../chat_controller.dart';
import 'composer.dart';
import 'thread_view.dart';

/// Isi layar percakapan: pesan yang bisa digulir di atas kolom tanya tetap.
class ChatBody extends StatelessWidget {
  const ChatBody({
    super.key,
    required this.chat,
    required this.scroll,
    required this.input,
    required this.focusNode,
    required this.onAsk,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
    required this.onInputChanged,
    required this.onSend,
  });

  final ChatController chat;
  final ScrollController scroll;
  final TextEditingController input;
  final FocusNode focusNode;
  final ValueChanged<String> onAsk;
  final ValueChanged<String> onRetry;
  final void Function(ChatMessage message, String rating) onRate;
  final ValueChanged<String> onNotice;
  final ValueChanged<String> onInputChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ThreadView(
            chat: chat,
            scroll: scroll,
            onAsk: onAsk,
            onRetry: onRetry,
            onRate: onRate,
            onNotice: onNotice,
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Composer(
              input: input,
              focusNode: focusNode,
              sending: chat.sending,
              canSend: chat.canAsk(input.text),
              saveIssue: chat.saveIssue,
              onChanged: onInputChanged,
              onSend: onSend,
              onStop: chat.stopAnswer,
            ),
          ),
        ),
      ],
    );
  }
}
