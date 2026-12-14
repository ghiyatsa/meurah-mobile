import 'dart:async';

import 'package:flutter/material.dart';

import '../../meurah_api.dart';
import '../auth/auth_controller.dart';
import '../auth/session_flows.dart';
import '../chat/keyboard_inset_watcher.dart';
import '../history/history_controller.dart';
import '../update/update_controller.dart';
import 'widgets/chat_app_bar.dart';
import '../history/widgets/chat_drawer.dart';
import '../history/widgets/delete_conversation_dialog.dart';
import 'chat_controller.dart';
import 'widgets/chat_body.dart';

/// Layar utama Meurah: percakapan, riwayat, akun, dan pembaruan.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with
        WidgetsBindingObserver,
        KeyboardInsetWatcher,
        SessionFlows {
  final _api = MeurahApi();
  late final _chat = ChatController(_api);
  late final _history = HistoryController(_api, _chat);
  late final _auth = AuthController(_api);
  late final _update = UpdateController(_api);

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _inputFocus = FocusNode();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _scaffold = GlobalKey<ScaffoldState>();

  String? _connectionIssue;

  /// Drawer terbuka ikut menentukan perilaku tombol back.
  bool _drawerOpen = false;

  @override
  AuthController get auth => _auth;

  @override
  UpdateController get update => _update;

  @override
  HistoryController get history => _history;

  @override
  ChatController get chat => _chat;

  @override
  GlobalKey<ScaffoldState> get scaffold => _scaffold;

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(_onFocusChanged);
    WidgetsBinding.instance.addObserver(this);
    _chat.signedIn = () => signedIn;
    _chat.onMessagesChanged = _scrollToEnd;
    _chat.onError = showMessage;
    _chat.onAnswerFinished = () => _history.refresh(silent: true);
    _history.signedIn = () => signedIn;
    _history.onError = showMessage;
    bindUpdatePrompt();
    bootstrap();
  }

  @override
  FocusNode get keyboardFocusNode => _inputFocus;

  void _onFocusChanged() {
    if (!_inputFocus.hasFocus) resetKeyboardVisibility();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    _api.dispose();
    _chat.dispose();
    _history.dispose();
    _auth.dispose();
    _update.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void showMessage(String message) {
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void setConnectionIssue(String? issue) {
    if (mounted) setState(() => _connectionIssue = issue);
  }

  @override
  void resetConversation() {
    _chat.reset();
    _input.clear();
    _inputFocus.unfocus();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  /// Satu pintu untuk kirim, contoh, dan coba lagi: kolom tanya dikosongkan
  /// hanya bila pertanyaannya benar-benar diterima.
  void _ask(String question, {bool retry = false}) {
    if (!_chat.canAsk(question)) return;
    _input.clear();
    setState(() {});
    unawaited(_chat.ask(question, retry: retry));
  }

  Future<void> _deleteConversation(ConversationSummary summary) async {
    if (!await confirmDeleteConversation(context, summary)) return;
    if (await _history.delete(summary)) showMessage('Percakapan dihapus.');
  }


  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messenger,
      child: PopScope(
        // Back saat kolom tanya fokus hanya melepas fokus; drawer yang
        // sedang terbuka tetap boleh ditutup dengan back.
        canPop: !_inputFocus.hasFocus || _drawerOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _inputFocus.hasFocus) _inputFocus.unfocus();
        },
        child: Scaffold(
          key: _scaffold,
          onDrawerChanged: (open) {
            if (mounted) setState(() => _drawerOpen = open);
          },
          // Bilah atas ikut mendengarkan percakapan: judul berubah tepat saat
          // percakapan dipilih, bukan saat halaman kebetulan di-rebuild
          // (mis. ketika drawer dibuka).
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(kToolbarHeight),
            child: ListenableBuilder(
              listenable: _chat,
              builder: (context, _) => ChatAppBar(
                title: _chat.conversationTitle,
                titleLoading: _chat.opening,
                connectionIssue: _connectionIssue != null,
                showNewConversation: _chat.messages.isNotEmpty,
                sending: _chat.sending,
                onOpenDrawer: () => _scaffold.currentState?.openDrawer(),
                onReconnect: bootstrap,
                onNewConversation: resetConversation,
              ),
            ),
          ),
          drawer: ChatDrawer(
            chat: _chat,
            history: _history,
            auth: _auth,
            update: _update,
            signedIn: signedIn,
            onNewConversation: resetConversation,
            onDelete: _deleteConversation,
            onLogin: openLoginSheet,
            onSignOut: openSignOutSheet,
            onUpdateTap: handleUpdateTap,
          ),
          body: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: _chat,
              builder: (context, _) => ChatBody(
                chat: _chat,
                scroll: _scroll,
                input: _input,
                focusNode: _inputFocus,
                onAsk: _ask,
                onRetry: (question) => _ask(question, retry: true),
                onRate: (message, rating) =>
                    unawaited(_chat.rate(message, rating)),
                onNotice: showMessage,
                onInputChanged: (_) => setState(() {}),
                onSend: () => _ask(_input.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
