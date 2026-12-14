import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import 'markdown_answer.dart';
import 'meurah_api.dart';

/// Aplikasi Meurah: percakapan akademik dengan riwayat dan kuota.

void main() {
  LucideIcons.forceCompileTimeTreeShaking();
  runApp(const MeurahApp());
}

const _accent = Color(0xFF2563EB);
const _ink = Color(0xFF111827);
const _inkSoft = Color(0xFF4B5563);

/// #646b76 = 5,8:1 di atas putih; abu terang #6B7280 hanya 4,4:1 dan gagal
/// untuk teks sekunder. Nilai ini disamakan dengan token web.
const _inkFaint = Color(0xFF646B76);
const _line = Color(0xFFE5E7EB);
const _surfaceTwo = Color(0xFFF4F4F5);
const _danger = Color(0xFFB91C1C);
const _dangerWash = Color(0xFFFEF2F2);

/// Sapaan layar muka, berganti tiap hari (7 variasi, indeks dari tanggal).
/// Sama dengan daftar web agar kedua aplikasi tidak berbeda gaya.
const _greetings = [
  'Mau telusuri apa hari ini?',
  'Ada yang ingin ditanyakan soal akademik?',
  'Butuh info KRS, UKT, atau cuti?',
  'Apa yang ingin kamu cari di dokumen akademik?',
  'Hari ini mau tanya soal apa?',
  'Silakan tanya soal jadwal kuliah, SKS, atau kelulusan.',
  'Mau cek aturan akademik yang mana?',
];

String _greetingForToday() {
  final days = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 86400000;
  return _greetings[days % _greetings.length];
}

/// Versi aplikasi yang sedang berjalan; dipakai membandingkan rilis server.
const kCurrentAppVersion = '1.3.1';

class MeurahApp extends StatelessWidget {
  const MeurahApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.light,
        ).copyWith(
          primary: _accent,
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: _ink,
          error: _danger,
          outline: _line,
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'GoogleSans',
    );
    return MaterialApp(
      title: 'Meurah',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: base.copyWith(
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          elevation: 0,
        ),
        dividerColor: _line,
        inputDecorationTheme: const InputDecorationTheme(
          border: InputBorder.none,
          hintStyle: TextStyle(color: _inkFaint),
        ),
        // Pesan singkat mengambang di atas kolom tanya, bukan menempel polos
        // di tepi bawah layar.
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _ink,
          contentTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            height: 1.4,
          ),
          elevation: 2,
          insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 84),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: const MeurahHome(),
    );
  }
}

class MeurahHome extends StatefulWidget {
  const MeurahHome({super.key});

  @override
  State<MeurahHome> createState() => _MeurahHomeState();
}

class _MeurahHomeState extends State<MeurahHome>
    with WidgetsBindingObserver {
  final _api = MeurahApi();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _inputFocus = FocusNode();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _scaffold = GlobalKey<ScaffoldState>();
  final List<ChatMessage> _messages = [];
  List<ConversationSummary> _conversations = [];
  AuthConfig? _authConfig;
  MeurahUser? _user;
  String? _conversationId;
  String _conversationTitle = '';
  String? _connectionIssue;
  String? _saveIssue;
  Completer<void>? _abort;
  bool _sending = false;
  bool _loadingHistory = false;
  bool _googleInitialized = false;
  AppUpdateInfo? _updateInfo;
  bool _checkingUpdate = false;
  bool _drawerOpen = false;

  /// Popup masuk hanya sekali per peluncuran — jangan menghadang berulang.
  bool _loginPrompted = false;
  bool _updatePrompted = false;

  /// Dialog masuk yang sedang terbuka; popup pembaruan menunggu giliran.
  Future<void>? _loginGate;

  bool get _googleAvailable => _authConfig?.enabled == true;

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void didChangeMetrics() {
    final visible = View.of(context).viewInsets.bottom > 0;
    if (!visible && _inputFocus.hasFocus) _inputFocus.unfocus();
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    _api.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final configFuture = _api.fetchAuthConfig();
      final userFuture = _api.restoreSession();
      final config = await configFuture;
      if (mounted) setState(() => _authConfig = config);
      final user = await userFuture;
      if (!mounted) return;
      setState(() {
        _user = user;
        _connectionIssue = null;
      });
      if (user != null) {
        unawaited(_refreshHistory(silent: true));
      } else {
        _loginGate = _promptLoginOnce();
      }
      unawaited(_checkForUpdate());
    } catch (error) {
      if (mounted) setState(() => _connectionIssue = error.toString());
    }
  }

  Future<void> _checkForUpdate() async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final info = await _api.fetchAppUpdateInfo(kCurrentAppVersion);
      if (!mounted) return;
      setState(() => _updateInfo = info);
      if (info != null) unawaited(_promptUpdate(info));
    } catch (_) {
      // Gagal memeriksa bukan alasan mengganggu; kartu pembaruan tetap
      // muncul di sidebar saat pemeriksaan berikutnya berhasil.
      if (mounted) setState(() => _updateInfo = null);
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  /// Tawarkan pembaruan sekali per peluncuran, setelah dialog masuk selesai.
  Future<void> _promptUpdate(AppUpdateInfo info) async {
    if (_updatePrompted) return;
    _updatePrompted = true;
    await _loginGate;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final update = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          info.required ? 'Pembaruan diperlukan' : 'Pembaruan tersedia',
        ),
        content: Text(info.message),
        actions: [
          if (!info.required)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Nanti'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Perbarui'),
          ),
        ],
      ),
    );
    if (update == true) await _openUpdateLink(info.downloadUrl);
  }

  /// Tawarkan masuk sekali saat aplikasi dibuka tanpa sesi tersimpan.
  Future<void> _promptLoginOnce() async {
    if (_loginPrompted || !_googleAvailable) return;
    _loginPrompted = true;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _showLoginSheet();
  }

  /// Lembar masuk dari bawah: penjelasan singkat lalu satu tombol Google.
  /// Dipakai popup pembuka dan tombol masuk di sidebar. Lembar baru ditutup
  /// setelah proses masuk benar-benar selesai.
  Future<bool> _showLoginSheet() async {
    if (!_googleAvailable) {
      _showMessage('Login Google belum diaktifkan pada layanan ini.');
      return false;
    }
    final signedIn = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        var busy = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> signIn() async {
              setSheetState(() {
                busy = true;
                error = null;
              });
              final message = await _signIn();
              if (!sheetContext.mounted) return;
              if (message == null) {
                Navigator.pop(sheetContext, true);
              } else {
                setSheetState(() {
                  busy = false;
                  error = message.isEmpty ? null : message;
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                24 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _MeurahMark(size: 34),
                  const SizedBox(height: 16),
                  const Text(
                    'Masuk ke Meurah',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'GoogleSans',
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Riwayat percakapan tersimpan dan bisa dibuka lagi dari perangkat lain.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _inkSoft,
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _danger, fontSize: 12.5),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: busy ? null : signIn,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: busy
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text('Menghubungkan…'),
                              ],
                            )
                          : const Text('Masuk dengan Google'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => Navigator.pop(sheetContext, false),
                    child: const Text('Nanti'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (signedIn != true || !mounted) return false;
    _scaffold.currentState?.closeDrawer();
    _resetConversation();
    return true;
  }

  Future<void> _refreshHistory({bool silent = false}) async {
    if (_user == null) return;
    if (!silent) setState(() => _loadingHistory = true);
    try {
      final conversations = await _api.listConversations();
      if (mounted) setState(() => _conversations = conversations);
    } catch (error) {
      if (!silent) _showMessage(error.toString());
    } finally {
      if (mounted && !silent) setState(() => _loadingHistory = false);
    }
  }

  /// Masuk lewat Google. Null bila berhasil, selain itu pesan kesalahannya.
  Future<String?> _signIn() async {
    final config = _authConfig;
    if (config?.enabled != true) {
      return 'Login Google belum diaktifkan pada layanan ini.';
    }
    try {
      if (!_googleInitialized) {
        final initialize = GoogleSignIn.instance.initialize(
          serverClientId: config!.googleClientId,
        );
        _googleInitialized = true;
        await initialize;
      }
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const MeurahApiException(
          'Login Google tidak didukung pada perangkat ini.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate();
      final credential = account.authentication.idToken;
      if (credential == null) {
        throw const MeurahApiException('Google tidak mengirim token masuk.');
      }
      final user = await _api.loginWithGoogle(credential);
      if (!mounted) return null;
      setState(() {
        _user = user;
        _connectionIssue = null;
      });
      unawaited(_refreshHistory(silent: true));
      _showMessage('Masuk sebagai ${user.email}.');
      return null;
    } catch (error) {
      final message = error.toString();
      if (message.toLowerCase().contains('canceled')) return '';
      return message;
    }
  }

  /// Konfirmasi keluar. Lembar tetap terbuka sampai proses selesai; setelah
  /// berhasil, tampilan direset ke layar utama tanpa percakapan lama.
  Future<void> _signOut() async {
    final user = _user;
    if (user == null) return;
    final signedOut = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        var busy = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> signOut() async {
              setSheetState(() {
                busy = true;
                error = null;
              });
              try {
                await _api.logout();
                await GoogleSignIn.instance.signOut();
                if (!mounted || !sheetContext.mounted) return;
                Navigator.pop(sheetContext, true);
              } catch (exception) {
                if (!sheetContext.mounted) return;
                setSheetState(() {
                  busy = false;
                  error = exception.toString();
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                24 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _Avatar(name: user.name ?? user.email, picture: user.picture),
                  const SizedBox(height: 12),
                  Text(
                    user.name ?? user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (user.name != null)
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _inkFaint, fontSize: 12),
                    ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _danger, fontSize: 12.5),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: busy ? null : signOut,
                      style: FilledButton.styleFrom(
                        backgroundColor: _dangerWash,
                        foregroundColor: _danger,
                        disabledBackgroundColor: _surfaceTwo,
                        disabledForegroundColor: _inkFaint,
                        minimumSize: const Size.fromHeight(48),
                        elevation: 0,
                      ),
                      child: busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _danger,
                              ),
                            )
                          : const Text('Keluar dari akun'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => Navigator.pop(sheetContext, false),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (signedOut != true || !mounted) return;
    setState(() {
      _user = null;
      _conversations = [];
      _saveIssue = null;
    });
    _scaffold.currentState?.closeDrawer();
    _resetConversation();
    _showMessage('Anda sudah keluar.');
  }

  void _newConversation() {
    if (_sending) return;
    _resetConversation();
  }

  /// Kosongkan percakapan aktif dan kembali ke layar muka. Dipakai tombol
  /// percakapan baru dan setelah masuk/keluar supaya percakapan lama tidak
  /// bisa dilanjutkan sebagai tamu.
  void _resetConversation() {
    final abort = _abort;
    if (abort != null && !abort.isCompleted) abort.complete();
    _abort = null;
    setState(() {
      _messages.clear();
      _conversationId = null;
      _conversationTitle = '';
      _saveIssue = null;
      _sending = false;
      _input.clear();
      _inputFocus.unfocus();
    });
  }

  String _newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _ask(String rawQuestion, {bool retry = false}) async {
    final question = rawQuestion.trim();
    if (question.length < 2 || _sending) return;
    _input.clear();

    final userIndex = retry
        ? _messages.lastIndexWhere((message) => message.isUser)
        : _messages.length;
    if (retry &&
        (userIndex < 0 ||
            userIndex + 1 >= _messages.length ||
            _messages[userIndex + 1].isUser)) {
      return;
    }
    final answer = retry
        ? _messages[userIndex + 1]
        : ChatMessage(
            role: 'assistant',
            content: '',
            streaming: true,
            searching: true,
          );
    setState(() {
      if (retry) {
        answer
          ..content = ''
          ..grounded = null
          ..messageId = null
          ..error = null
          ..searching = true
          ..stopped = false;
      } else {
        _conversationId ??= _newId();
        if (_messages.isEmpty) _conversationTitle = question;
        _messages.add(ChatMessage(role: 'user', content: question));
        _messages.add(answer);
      }
      answer.streaming = true;
      _sending = true;
      _saveIssue = null;
    });
    _scrollToEnd();
    await _streamAnswer(question, userIndex, answer);
  }

  Future<void> _streamAnswer(
    String question,
    int userIndex,
    ChatMessage answer,
  ) async {
    final previousMessages = _messages.take(userIndex).toList();
    String? previousQuestion;
    for (final message in previousMessages.reversed) {
      if (message.isUser) {
        previousQuestion = message.content;
        break;
      }
    }
    final turns = <HistoryTurn>[];
    for (var index = 0; index + 1 < previousMessages.length; index++) {
      final user = previousMessages[index];
      final assistant = previousMessages[index + 1];
      if (user.isUser && !assistant.isUser) {
        turns.add(
          HistoryTurn(
            user.content.length > 500
                ? user.content.substring(0, 500)
                : user.content,
            assistant.content.length > 2000
                ? assistant.content.substring(0, 2000)
                : assistant.content,
          ),
        );
        index++;
      }
    }
    final abort = Completer<void>();
    _abort = abort;
    var receivedDone = false;
    try {
      await _api.streamChat(
        question: question,
        previousQuestion: previousQuestion,
        history: turns.length > 3 ? turns.sublist(turns.length - 3) : turns,
        conversationId: _conversationId,
        abortTrigger: abort.future,
        onOpen: () async {
          if (mounted && _user != null) await _refreshHistory(silent: true);
        },
        onDelta: (text) {
          if (!mounted) return;
          setState(() => answer.content += text);
          _scrollToEnd();
        },
        onDone: (grounded, messageId) {
          receivedDone = true;
          if (!mounted) return;
          setState(() {
            answer
              ..grounded = grounded
              ..messageId = messageId;
          });
        },
        onError: (message) {
          if (mounted) setState(() => answer.error = message);
        },
      );
      if (!receivedDone && answer.error == null && !answer.stopped) {
        answer.error = 'Jawaban terputus karena gangguan teknis. Coba lagi.';
      }
    } catch (error) {
      if (!answer.stopped) {
        answer.error = error is MeurahApiException
            ? error.message
            : 'Sambungan terganggu. Periksa internet lalu coba lagi.';
      }
    } finally {
      if (identical(_abort, abort)) _abort = null;
      if (mounted) {
        setState(() {
          answer.streaming = false;
          _sending = false;
        });
      }
    }
    // Simpan juga saat gagal atau dihentikan: backend sudah mencatat
    // pertanyaan sejak awal, dan jawaban parsial tetap berguna di riwayat.
    await _saveCurrentConversation(silent: true);
    if (mounted && _user != null) await _refreshHistory(silent: true);
  }

  void _stopAnswer() {
    final abort = _abort;
    if (abort == null || abort.isCompleted) return;
    final answer = _messages.isNotEmpty ? _messages.last : null;
    setState(() {
      if (answer != null && !answer.isUser) {
        answer
          ..stopped = true
          ..streaming = false;
      }
    });
    abort.complete();
  }

  Future<void> _saveCurrentConversation({bool silent = false}) async {
    final id = _conversationId;
    if (_user == null ||
        id == null ||
        _messages.isEmpty ||
        _messages.any((message) => message.streaming)) {
      return;
    }
    try {
      await _api.saveConversation(id, _conversationTitle, _messages);
      if (mounted) setState(() => _saveIssue = null);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saveIssue = error.toString());
      if (!silent) _showMessage(error.toString());
    }
  }

  Future<void> _openConversation(ConversationSummary summary) async {
    if (_sending) return;
    try {
      final conversation = await _api.getConversation(summary.id);
      if (!mounted) return;
      setState(() {
        _conversationId = conversation.id;
        _conversationTitle = conversation.title;
        _messages
          ..clear()
          ..addAll(conversation.messages);
      });
      _scrollToEnd();
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _deleteConversation(ConversationSummary summary) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus percakapan?'),
        content: Text(
          '“${summary.title}” akan dihapus dari riwayat akun Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (delete != true) return;
    try {
      await _api.deleteConversation(summary.id);
      if (!mounted) return;
      setState(() {
        _conversations.removeWhere((item) => item.id == summary.id);
        if (_conversationId == summary.id) {
          _messages.clear();
          _conversationId = null;
          _conversationTitle = '';
        }
      });
      _showMessage('Percakapan dihapus.');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _rateAnswer(ChatMessage message, String rating) async {
    final id = message.messageId;
    if (id == null || message.feedback != null) return;
    try {
      await _api.submitFeedback(rating: rating);
      if (mounted) setState(() => message.feedback = rating);
    } catch (error) {
      _showMessage(error.toString());
    }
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

  void _showMessage(String message) {
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
            if (mounted && _drawerOpen != open) {
              setState(() => _drawerOpen = open);
            }
          },
          appBar: AppBar(
          leadingWidth: 48,
          titleSpacing: 2,
          leading: IconButton(
            tooltip: 'Buka riwayat',
            onPressed: () => _scaffold.currentState?.openDrawer(),
            icon: const Icon(LucideIcons.panelLeftOpen, size: 20),
          ),
          title: _conversationTitle.isEmpty
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MeurahMark(size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Meurah',
                      style: TextStyle(fontFamily: 'GoogleSans', fontSize: 18),
                    ),
                  ],
                )
              : Text(
                  _conversationTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'GoogleSans',
                    fontSize: 18,
                  ),
                ),
          actions: [
            if (_connectionIssue != null)
              Tooltip(
                message: 'Layanan belum tersambung',
                child: IconButton(
                  onPressed: _bootstrap,
                  icon: const Icon(LucideIcons.cloudOff, size: 20),
                ),
              ),
            if (_messages.isNotEmpty)
              IconButton(
                tooltip: 'Percakapan baru',
                onPressed: _sending ? null : _newConversation,
                icon: const Icon(LucideIcons.messageCirclePlus, size: 20),
              ),
            const SizedBox(width: 8),
          ],
        ),
        drawer: _sidebar(),
        body: SafeArea(top: false, child: _chatPage()),
        ),
      ),
    );
  }

  Widget _chatPage() {
    final empty = _messages.isEmpty;
    return Column(
      children: [
        Expanded(
          // Pertanyaan pertama menggantikan layar muka dengan percakapan.
          // Silang-pudar ringan membuat pergantiannya mengalir, bukan berkedip.
          child: AnimatedSwitcher(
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
            child: empty
                ? KeyedSubtree(
                    key: const ValueKey('welcome'),
                    child: _welcome(),
                  )
                : KeyedSubtree(
                    key: const ValueKey('thread'),
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final question = message.isUser
                            ? message.content
                            : index > 0
                            ? _messages[index - 1].content
                            : '';
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _messageView(message, question),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: _composer(),
          ),
        ),
      ],
    );
  }

  Widget _welcome() {
    const examples = [
      'Bagaimana prosedur pengisian KRS bagi mahasiswa aktif?',
      'Apa syarat mengajukan cuti akademik?',
      'Kapan batas akhir pembayaran UKT?',
      'Apa saja syarat kelulusan dan yudisium?',
    ];
    return LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight - 52),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _MeurahMark(size: 28),
                  const SizedBox(height: 20),
                  Text(
                    _greetingForToday(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _ink,
                      fontFamily: 'GoogleSans',
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      height: 1.12,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tanyakan soal KRS, UKT, cuti akademik, atau kelulusan. Meurah menjawab dari dokumen resmi Universitas Malikussaleh.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _inkSoft,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final example in examples)
                        Material(
                          color: Colors.white,
                          shape: const StadiumBorder(
                            side: BorderSide(color: _line),
                          ),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: _sending ? null : () => _ask(example),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Text(
                                example,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: _inkSoft,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _composer() {
    final canSend = _input.text.trim().length >= 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_saveIssue != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _saveIssue!,
                  style: const TextStyle(color: _danger, fontSize: 12),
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
                  color: _inputFocus.hasFocus ? _accent : _line,
                ),
                borderRadius: BorderRadius.circular(_inputFocus.hasFocus ? 20 : 26),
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
                      right: _inputFocus.hasFocus ? 0 : 50,
                      bottom: _inputFocus.hasFocus ? 52 : 0,
                    ),
                    child: TextField(
                      controller: _input,
                      focusNode: _inputFocus,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 500,
                      enabled: !_sending,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Tanya soal akademik…',
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(vertical: 11),
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) {
                        if (canSend && !_sending) _ask(_input.text);
                      },
                    ),
                  ),
                  // Ukuran tombol kirim tetap; posisinya yang berpindah.
                  SizedBox.square(
                    dimension: 44,
                    child: IconButton.filled(
                      tooltip: _sending ? 'Hentikan jawaban' : 'Kirim pertanyaan',
                      onPressed: _sending
                          ? _stopAnswer
                          : canSend
                          ? () => _ask(_input.text)
                          : null,
                      style: IconButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: _surfaceTwo,
                        disabledForegroundColor: _inkFaint,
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
                          _sending
                              ? LucideIcons.square
                              : LucideIcons.arrowUp,
                          size: 20,
                          key: ValueKey<bool>(_sending),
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

  Widget _messageView(ChatMessage message, String question) {
    if (message.isUser) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              decoration: const BoxDecoration(
                color: _surfaceTwo,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(6),
                ),
              ),
              child: SelectableText(
                message.content,
                style: const TextStyle(color: _ink, height: 1.5),
              ),
            ),
          ),
        ),
      );
    }

    final isRefusal = message.grounded == false && message.error == null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message.streaming && message.content.isEmpty)
            Row(
              children: [
                const _BreathingMark(size: 18),
                const SizedBox(width: 10),
                Text(
                  message.searching
                      ? 'Menelusuri dokumen akademik…'
                      : 'Menyusun jawaban…',
                  style: const TextStyle(color: _inkFaint),
                ),
              ],
            )
          else if (message.error != null && message.content.isEmpty)
            _errorBlock(message.error!, question)
          else if (isRefusal)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                border: Border.all(color: _line),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(LucideIcons.info, size: 18, color: _inkFaint),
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
                    style: const TextStyle(height: 1.55, color: _inkSoft),
                  ),
                ],
              ),
            )
          else if (message.content.isNotEmpty)
            ChatMarkdown(
              content: message.content,
              onLinkError: () => _showMessage('Tautan tidak dapat dibuka.'),
            )
          else if (message.content.isEmpty && message.error == null)
            const SizedBox.shrink(),
          if (message.stopped)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Dihentikan — jawaban di atas belum lengkap.',
                style: TextStyle(color: _inkFaint, fontSize: 12),
              ),
            ),
          if (message.error != null && message.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${message.error} Jawaban di atas mungkin belum lengkap.',
                style: const TextStyle(
                  color: _danger,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          if (!message.streaming &&
              message.error != null &&
              message.content.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _ask(question, retry: true),
                icon: const Icon(LucideIcons.refreshCw),
                label: const Text('Coba lagi'),
              ),
            ),
          if (!message.streaming && message.stopped)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _ask(question, retry: true),
                icon: const Icon(LucideIcons.refreshCw),
                label: const Text('Coba lagi'),
              ),
            ),
          if (!message.streaming &&
              message.error == null &&
              !message.stopped &&
              message.content.isNotEmpty)
            Padding(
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
                      _showMessage('Jawaban disalin.');
                    },
                    icon: const Icon(LucideIcons.copy, size: 15),
                    color: _inkFaint,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size.zero,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  if (message.messageId != null) ...[
                    IconButton(
                      tooltip: 'Jawaban berguna',
                      onPressed: message.feedback == null
                          ? () => _rateAnswer(message, 'up')
                          : null,
                      color: message.feedback == 'up' ? _accent : _inkFaint,
                      icon: const Icon(LucideIcons.thumbsUp, size: 15),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: Size.zero,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Jawaban kurang berguna',
                      onPressed: message.feedback == null
                          ? () => _rateAnswer(message, 'down')
                          : null,
                      color: message.feedback == 'down' ? _danger : _inkFaint,
                      icon: const Icon(LucideIcons.thumbsDown, size: 15),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: Size.zero,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                    if (message.feedback != null)
                      const Text(
                        'Terima kasih atas penilaiannya.',
                        style: TextStyle(color: _inkFaint, fontSize: 11),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _errorBlock(String error, String question) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _dangerWash,
      border: Border.all(color: const Color(0xFFFECACA)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(error, style: const TextStyle(color: _danger, height: 1.5)),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () => _ask(question, retry: true),
          icon: const Icon(LucideIcons.refreshCw),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );

  /// Panel riwayat — drawer di ponsel, bentuknya mengikuti panel web.
  Widget _sidebar() {
    return Drawer(
      width: min(312.0, MediaQuery.sizeOf(context).width * 0.88),
      backgroundColor: Colors.white,
      elevation: 12,
      // Sudut kanan membulat; sisi kiri menempel tepi layar.
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
        side: BorderSide(color: _line),
      ),
      child: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Tutup riwayat',
                    onPressed: () => Navigator.pop(context),
                    color: _inkSoft,
                    icon: const Icon(LucideIcons.panelLeftClose, size: 20),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        Navigator.pop(context);
                        _newConversation();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            _MeurahMark(size: 22),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Meurah',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'GoogleSans',
                                  fontSize: 20,
                                  color: _ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              child: Material(
                color: _surfaceTwo,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _sending
                      ? null
                      : () {
                          Navigator.pop(context);
                          _newConversation();
                        },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(
                      children: [
                        _ComposeBadge(),
                        SizedBox(width: 10),
                        Text(
                          'Percakapan baru',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: _historyList()),
            const Divider(height: 1),
            if (_updateInfo != null) _updateCard(_updateInfo!),
            _sidebarFooter(),
          ],
        ),
      ),
    );
  }

  Widget _updateCard(AppUpdateInfo info) {
    final required = info.required;
    final color = required ? _danger : _accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Material(
        color: required ? _dangerWash : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openUpdateLink(info.downloadUrl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Icon(
                  required ? LucideIcons.triangleAlert : LucideIcons.info,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        required ? 'Pembaruan diperlukan' : 'Pembaruan tersedia',
                        style: TextStyle(
                          color: color,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        info.message,
                        style: const TextStyle(
                          color: _inkSoft,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(LucideIcons.chevronRight, size: 16, color: _inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openUpdateLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host != 'meurah.ghiyatsa.web.id') {
      _showMessage('Tautan pembaruan tidak valid.');
      return;
    }
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _showMessage('Tautan tidak dapat dibuka.');
      }
    } catch (_) {
      _showMessage('Tautan tidak dapat dibuka.');
    }
  }

  Widget _historyList() {
    if (_user == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Text(
          'Masuk untuk menyimpan dan membuka riwayat.',
          style: TextStyle(color: _inkFaint, fontSize: 12.5, height: 1.5),
        ),
      );
    }
    if (_loadingHistory) {
      return _historySkeleton();
    }
    if (_conversations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 28, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Belum ada riwayat',
              style: TextStyle(
                fontFamily: 'GoogleSans',
                fontSize: 15,
                color: _inkSoft,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Percakapan yang Anda mulai akan muncul di sini.',
              style: TextStyle(color: _inkFaint, fontSize: 11.5, height: 1.5),
            ),
          ],
        ),
      );
    }
    final groups = <String, List<ConversationSummary>>{};
    for (final item in _conversations) {
      groups.putIfAbsent(_groupLabel(item.updatedAt), () => []).add(item);
    }
    return RefreshIndicator(
      onRefresh: _refreshHistory,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        children: [
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
              child: Text(
                group.key,
                style: const TextStyle(
                  color: _inkFaint,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            for (final item in group.value) _historyRow(item),
          ],
        ],
      ),
    );
  }

  /// Kerangka daftar riwayat — bentuk yang sama dengan baris asli supaya
  /// panel tidak melompat saat isinya tiba.
  Widget _historySkeleton() {
    const widths = [0.8, 0.6, 0.92, 0.66, 0.84, 0.74];
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 10,
            margin: const EdgeInsets.only(left: 8, bottom: 12),
            decoration: BoxDecoration(
              color: _line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          for (final width in widths)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: width,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: _line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _historyRow(ConversationSummary item) {
    final active = item.id == _conversationId;
    return Material(
      color: active ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _loadingHistory
            ? null
            : () {
                Navigator.pop(context);
                _openConversation(item);
              },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? _ink : _inkSoft,
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus percakapan',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                color: _inkFaint,
                onPressed: () => _deleteConversation(item),
                icon: const Icon(LucideIcons.trash2, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebarFooter() {
    final user = _user;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: user == null
          ? InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _googleAvailable ? _showLoginSheet : null,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Row(
                  children: [
                    Icon(LucideIcons.circleUser, color: _inkFaint, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Masuk dengan Google',
                            style: TextStyle(
                              color: _ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Simpan riwayat percakapan',
                            style: TextStyle(color: _inkFaint, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Row(
              children: [
                _Avatar(name: user.name ?? user.email, picture: user.picture),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name ?? user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.name == null ? 'Akun Google' : user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _inkFaint, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Akun dan keluar',
                  onPressed: () {
                    // Tutup panel dulu agar lembar konfirmasi tidak
                    // bertumpuk di atas drawer.
                    _scaffold.currentState?.closeDrawer();
                    _signOut();
                  },
                  color: _inkFaint,
                  icon: const Icon(LucideIcons.logOut, size: 18),
                ),
              ],
            ),
    );
  }

  String _groupLabel(double timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      (timestamp * 1000).round(),
    );
    final today = DateTime.now();
    final days = DateTime(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime(date.year, date.month, date.day)).inDays;
    if (days <= 0) return 'Hari ini';
    if (days == 1) return 'Kemarin';
    if (days < 7) return '7 hari terakhir';
    if (days < 30) return '30 hari terakhir';
    return 'Lebih lama';
  }
}

class _ComposeBadge extends StatelessWidget {
  const _ComposeBadge();

  @override
  Widget build(BuildContext context) =>
      const Icon(LucideIcons.messageCirclePlus, size: 22, color: _accent);
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.picture});
  final String name;
  final String? picture;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final fallback = Container(
      color: _surfaceTwo,
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: const TextStyle(color: _inkSoft, fontSize: 13),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: 36,
        child: picture == null || picture!.isEmpty
            ? fallback
            : Image.network(
                picture!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _MeurahMark extends StatelessWidget {
  const _MeurahMark({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Meurah',
    image: true,
    child: ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MeurahMarkPainter(_accent),
      ),
    ),
  );
}

/// Lambang yang berdenyut pelan saat menunggu jawaban.
class _BreathingMark extends StatefulWidget {
  const _BreathingMark({required this.size});
  final double size;

  @override
  State<_BreathingMark> createState() => _BreathingMarkState();
}

class _BreathingMarkState extends State<_BreathingMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1).animate(curve),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(curve),
        child: _MeurahMark(size: widget.size),
      ),
    );
  }
}

/// Flutter rendering of the same 24x24 paths used by the web logo.
class _MeurahMarkPainter extends CustomPainter {
  const _MeurahMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = color;

    final leftPage = Path()
      ..moveTo(11.18, 21.41)
      ..cubicTo(10.07, 20.14, 9.02, 19.23, 7.87, 18.55)
      ..cubicTo(5.99, 17.44, 3.84, 16.95, 1.73, 17.16)
      ..cubicTo(1.52, 17.18, 1.34, 17.19, 1.33, 17.18)
      ..cubicTo(1.32, 17.17, 1.28, 16.66, 1.16, 14.86)
      ..cubicTo(1.07, 13.54, 1, 12.59, 0.91, 11.62)
      ..cubicTo(0.9, 11.46, 0.87, 11.1, 0.85, 10.82)
      ..cubicTo(0.75, 9.61, 0.65, 8.84, 0.48, 7.97)
      ..cubicTo(0.38, 7.44, 0.37, 7.45, 0.69, 7.48)
      ..cubicTo(3.3, 7.65, 5.22, 8.07, 7.09, 8.86)
      ..cubicTo(8.82, 9.6, 10, 10.48, 10.82, 11.65)
      ..cubicTo(11.03, 11.94, 11.33, 12.53, 11.41, 12.79)
      ..cubicTo(11.45, 12.91, 11.46, 13.33, 11.45, 17.32)
      ..lineTo(11.44, 21.72)
      ..close();

    final rightPage = Path()
      ..moveTo(12.41, 17.17)
      ..lineTo(12.42, 12.84)
      ..cubicTo(13.56, 10.19, 16.61, 8.44, 20.98, 7.7)
      ..cubicTo(21.77, 7.57, 23.36, 7.42, 23.52, 7.47)
      ..cubicTo(23.6, 7.5, 23.6, 7.53, 23.52, 7.93)
      ..cubicTo(23.29, 9.06, 23.11, 10.65, 22.96, 12.8)
      ..cubicTo(22.76, 15.76, 22.66, 17.16, 22.64, 17.18)
      ..cubicTo(22.63, 17.19, 22.5, 17.18, 22.35, 17.17)
      ..cubicTo(20.49, 16.94, 18.36, 17.34, 16.53, 18.26)
      ..cubicTo(15.1, 18.97, 13.97, 19.85, 12.64, 21.25)
      ..lineTo(12.41, 21.5)
      ..close();

    final person = Path()
      ..moveTo(11.85, 9.58)
      ..cubicTo(11.53, 8.86, 11.08, 8.29, 10.32, 7.65)
      ..cubicTo(9.24, 6.75, 8.92, 6.14, 8.97, 5.12)
      ..cubicTo(9.05, 3.52, 10.39, 2.28, 12.04, 2.28)
      ..cubicTo(13.7, 2.28, 14.99, 3.59, 14.98, 5.26)
      ..cubicTo(14.98, 6.11, 14.65, 6.76, 13.87, 7.45)
      ..cubicTo(12.95, 8.25, 12.49, 8.8, 12.11, 9.53)
      ..lineTo(11.96, 9.82)
      ..close();

    canvas
      ..drawPath(leftPage, paint)
      ..drawPath(rightPage, paint)
      ..drawPath(person, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_MeurahMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
