import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_motion.dart';
import '../../app/meurah_page_route.dart';
import '../../meurah_api.dart';
import '../../widgets/floating_app_bar.dart';
import '../auth/auth_controller.dart';
import '../auth/session_flows.dart';
import '../chat/keyboard_inset_watcher.dart';
import '../history/history_controller.dart';
import '../settings/settings_page.dart';
import '../update/update_controller.dart';
import 'widgets/chat_app_bar.dart';
import '../history/widgets/chat_drawer.dart';
import '../history/widgets/history_search_popup.dart';
import 'chat_controller.dart';
import 'widgets/chat_body.dart';

/// Layar utama Meurah: percakapan, riwayat, akun, dan pembaruan.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with WidgetsBindingObserver, KeyboardInsetWatcher, SessionFlows {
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

  /// Kunci pil header + tepi bawahnya terukur dari atas layar.
  /// Padding atas konten dihitung dari pengukuran ini, bukan rumus
  /// inset, karena inset di konteks body tidak sama dengan posisi pill.
  final _pillKey = GlobalKey();
  double? _headerBottom;

  /// Auto reconnect: timer percobaan ulang saat koneksi bermasalah,
  /// dengan jeda yang memanjang (2, 4, 8, lalu 15 detik).
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _reconnectInFlight = false;

  /// Drawer terbuka ikut menentukan perilaku tombol back.
  bool _drawerOpen = false;

  /// Jarak dari ujung bawah yang masih dianggap "menempel" pada jawaban
  /// terbaru. Di luar jarak ini pengguna sedang membaca ke atas, jadi delta
  /// baru tidak boleh menyeret layar kembali ke bawah.
  static const _stickThreshold = 240.0;

  bool _stickToBottom = true;

  /// Animasi gulir programatik sedang berjalan; selama itu _onScroll tidak
  /// boleh membalik _stickToBottom hanya karena animasi tertinggal dari
  /// konten yang tumbuh saat streaming.
  bool _autoScrolling = false;
  int _scrollAnimToken = 0;
  bool _showJumpToBottom = false;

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
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addObserver(this);
    _chat.signedIn = () => signedIn;
    _chat.cacheUserKey = () => _auth.user?.email;
    _chat.onMessagesChanged = _scrollToEnd;
    _chat.onError = showMessage;
    _chat.onConnected = () {
      if (_connectionIssue != null) setConnectionIssue(null);
    };
    _chat.onAnswerFinished = () async {
      unawaited(_history.refresh(silent: true));
      _keepPinnedToBottom();
    };
    _history.signedIn = () => signedIn;
    _history.onError = showMessage;
    bindUpdatePrompt();
    bootstrap();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePill());
  }

  @override
  FocusNode get keyboardFocusNode => _inputFocus;

  void _onFocusChanged() {
    if (!_inputFocus.hasFocus) resetKeyboardVisibility();
    if (mounted) setState(() {});
    if (_inputFocus.hasFocus) _keepPinnedToBottom();
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _input.dispose();
    _inputFocus.dispose();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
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
      ..showSnackBar(SnackBar(content: Text(friendlyErrorMessage(message))));
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePill());
    _keepPinnedToBottom();
  }

  /// Ukur tepi bawah pill header langsung dari render object-nya.
  void _measurePill() {
    final box = _pillKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !mounted) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    if (_headerBottom == null || (bottom - _headerBottom!).abs() > 0.5) {
      setState(() => _headerBottom = bottom);
    }
  }

  @override
  void setConnectionIssue(String? issue) {
    if (mounted) setState(() => _connectionIssue = issue);
    _chat.setOnline(issue == null);
    if (issue == null) {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _reconnectAttempt = 0;
    } else {
      _scheduleReconnect();
    }
  }

  /// Jadwalkan percobaan ulang berikutnya dengan jeda yang memanjang.
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    if (!mounted) return;
    final attempt = _reconnectAttempt++;
    final seconds = attempt >= 3 ? 15 : 2 << attempt;
    _reconnectTimer = Timer(Duration(seconds: seconds), _attemptReconnect);
  }

  /// Satu percobaan ulang; kegagalan terjadwal lagi lewat
  /// [setConnectionIssue], keberhasilan membatalkannya.
  void _attemptReconnect() {
    if (_reconnectInFlight || _connectionIssue == null || !mounted) return;
    _reconnectInFlight = true;
    unawaited(bootstrap().whenComplete(() => _reconnectInFlight = false));
  }

  /// Muat ulang manual (ikon awan di header): mulai lagi dari jeda awal.
  void _reconnectManually() {
    _reconnectAttempt = 0;
    _reconnectTimer?.cancel();
    _attemptReconnect();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Kembali ke app: coba sambung lagi segera, tidak menunggu timer.
    if (state == AppLifecycleState.resumed && _connectionIssue != null) {
      _reconnectTimer?.cancel();
      _attemptReconnect();
    }
  }

  @override
  void resetConversation() {
    _chat.reset();
    _input.clear();
    _inputFocus.unfocus();
    _stickToBottom = true;
    if (_showJumpToBottom && mounted) {
      setState(() => _showJumpToBottom = false);
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final away =
        pos.maxScrollExtent > 16 &&
        pos.maxScrollExtent - pos.pixels > _stickThreshold;
    if (!_autoScrolling) _stickToBottom = !away;
    if (away != _showJumpToBottom && mounted) {
      setState(() => _showJumpToBottom = away);
    }
  }

  /// Gulir ke ujung hanya saat pengguna memang sedang di bawah. [force]
  /// dipakai setelah pertanyaan sendiri dikirim, ketika selalu benar untuk
  /// kembali ke jawaban terbaru.
  void _scrollToEnd({bool force = false}) {
    if (force) {
      _stickToBottom = true;
      if (_showJumpToBottom && mounted) {
        setState(() => _showJumpToBottom = false);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (!force && !_stickToBottom) return;
      final target = _scroll.position.maxScrollExtent;
      if ((target - _scroll.position.pixels).abs() < 2) {
        _onScroll();
        return;
      }
      _autoScrolling = true;
      final token = ++_scrollAnimToken;
      _scroll
          .animateTo(
            target,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          )
          .whenComplete(() {
            if (token == _scrollAnimToken) _autoScrolling = false;
          });
    });
  }

  /// Pertahankan posisi di ujung bawah saat viewport berubah karena
  /// keyboard muncul/hilang atau kolom input membesar (fokus, multiline),
  /// selama pengguna memang sedang menempel di bawah.
  void _keepPinnedToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stickToBottom || !_scroll.hasClients) return;
      final position = _scroll.position;
      final target = position.maxScrollExtent;
      if ((target - position.pixels).abs() > 0.5) position.jumpTo(target);
    });
  }

  void _jumpToBottom() {
    unawaited(HapticFeedback.selectionClick());
    _scrollToEnd(force: true);
  }

  /// Satu pintu untuk kirim, contoh, dan coba lagi: kolom tanya dikosongkan
  /// hanya bila pertanyaannya benar-benar diterima.
  void _ask(String question, {bool retry = false}) {
    if (!_chat.canAsk(question)) return;
    unawaited(HapticFeedback.selectionClick());
    _input.clear();
    setState(() {});
    // Kirim berarti selesai mengetik: lepas fokus agar keyboard menutup
    // dan composer kembali ke bentuk tidak fokus.
    _inputFocus.unfocus();
    unawaited(_chat.ask(question, retry: retry));
    _scrollToEnd(force: true);
  }

  Future<bool> _deleteConversation(ConversationSummary summary) async {
    final deleted = await _history.delete(summary);
    if (deleted) showMessage('Percakapan dihapus.');
    return deleted;
  }

  /// Pemeriksaan pembaruan manual dari Pengaturan. Mengembalikan pesan
  /// untuk snackbar halaman Pengaturan, atau null bila dialog
  /// pembaruan sudah ditampilkan.
  Future<String?> _checkUpdateManually() async {
    final info = await _update.check(manual: true);
    if (!mounted) return null;
    if (info != null) return null;
    return _update.checkFailed
        ? 'Gagal memeriksa pembaruan. Periksa koneksi lalu coba lagi.'
        : 'Aplikasi sudah versi terbaru.';
  }

  /// Popup melayang pencarian riwayat dari ikon cari di home,
  /// menempel di bawah pill header dan mengembang ke bawah.
  Future<void> _openSearch() async {
    final topInset =
        MediaQuery.viewPaddingOf(context).top +
        FloatingAppBar.topMargin +
        FloatingAppBar.barHeight;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup pencarian',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: AppMotion.duration(context, AppMotion.small),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, topInset + 10, 12, 12),
            child: ListenableBuilder(
              listenable: _history,
              builder: (context, _) => HistorySearchPopup(
                conversations: _history.conversations,
                activeConversationId: _chat.conversationId,
                onOpen: (item) {
                  Navigator.pop(dialogContext);
                  unawaited(_history.open(item));
                },
                onDelete: _deleteConversation,
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.03),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
    );
  }

  void _openSettings() {
    unawaited(
      Navigator.push<void>(
        context,
        MeurahPageRoute<void>(
          builder: (_) => ListenableBuilder(
            listenable: _update,
            builder: (context, _) => SettingsPage(
              user: _auth.user,
              checkingUpdate: _update.checking,
              onCheckUpdate: _checkUpdateManually,
            ),
          ),
          transitionDurationOverride: AppMotion.duration(
            context,
            AppMotion.medium,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Berlangganan tema: seluruh subtree dibangun ulang saat brightness
    // sistem berubah, termasuk widget yang hanya membaca token warna.
    Theme.of(context);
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
          extendBodyBehindAppBar: true,
          onDrawerChanged: (open) {
            if (mounted) setState(() => _drawerOpen = open);
          },
          // Bilah atas ikut mendengarkan percakapan: judul berubah tepat saat
          // percakapan dipilih, bukan saat halaman kebetulan di-rebuild
          // (mis. ketika drawer dibuka).
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(
              ChatAppBar.barHeight + ChatAppBar.topMargin,
            ),
            child: ListenableBuilder(
              listenable: _chat,
              builder: (context, _) => ChatAppBar(
                title: _chat.conversationTitle,
                titleLoading: _chat.opening,
                connectionIssue: _connectionIssue != null,
                showNewConversation: _chat.messages.isNotEmpty,
                sending: _chat.sending,
                onOpenDrawer: () => _scaffold.currentState?.openDrawer(),
                onReconnect: _reconnectManually,
                onNewConversation: resetConversation,
                onSearch: _openSearch,
                pillKey: _pillKey,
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
            onSettings: _openSettings,
            onUpdateTap: handleUpdateTap,
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([_chat, _auth]),
                    builder: (context, _) => ChatBody(
                      chat: _chat,
                      scroll: _scroll,
                      input: _input,
                      focusNode: _inputFocus,
                      signedIn: signedIn,
                      showJumpToBottom: _showJumpToBottom,
                      headerBottomInset:
                          _headerBottom ??
                          MediaQuery.viewPaddingOf(context).top +
                              FloatingAppBar.topMargin +
                              FloatingAppBar.barHeight,
                      onJumpToBottom: _jumpToBottom,
                      onAsk: _ask,
                      onRetry: (question) => _ask(question, retry: true),
                      onRate: (message, rating) {
                        unawaited(HapticFeedback.selectionClick());
                        unawaited(_chat.rate(message, rating));
                      },
                      onNotice: showMessage,
                      onSend: () => _ask(_input.text),
                      onLogin: openLoginSheet,
                      onInputHeightChanged: _keepPinnedToBottom,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
