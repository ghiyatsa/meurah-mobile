import 'package:flutter/material.dart';

import '../../../meurah_api.dart';
import '../../auth/auth_controller.dart';
import '../../chat/chat_controller.dart';
import '../history_controller.dart';
import '../../update/update_controller.dart';
import 'history_drawer.dart';

/// Drawer riwayat yang ikut berubah saat salah satu controller berubah.
class ChatDrawer extends StatelessWidget {
  const ChatDrawer({
    super.key,
    required this.chat,
    required this.history,
    required this.auth,
    required this.update,
    required this.signedIn,
    required this.onNewConversation,
    required this.onDelete,
    required this.onLogin,
    required this.onSignOut,
    required this.onSettings,
    required this.onUpdateTap,
  });

  final ChatController chat;
  final HistoryController history;
  final AuthController auth;
  final UpdateController update;
  final bool signedIn;
  final VoidCallback onNewConversation;
  final Future<bool> Function(ConversationSummary) onDelete;
  final VoidCallback onLogin;
  final VoidCallback onSignOut;
  final VoidCallback onSettings;
  final ValueChanged<String> onUpdateTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([chat, history, auth, update]),
      builder: (context, _) => HistoryDrawer(
        signedIn: signedIn,
        loading: history.loading,
        conversations: history.conversations,
        activeConversationId: chat.conversationId,
        sending: chat.sending,
        user: auth.user,
        googleAvailable: auth.googleAvailable,
        updateInfo: update.info,
        hasMore: signedIn && !history.loadedFull && !history.loading,
        onNewConversation: onNewConversation,
        onOpen: history.open,
        onDelete: onDelete,
        onRefresh: history.refresh,
        onLogin: onLogin,
        onSignOut: onSignOut,
        onSettings: onSettings,
        onUpdateTap: onUpdateTap,
      ),
    );
  }
}
