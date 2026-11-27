import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import 'meurah_api.dart';

/// THESIS: A student can ask one academic question and verify the answer at its source.
/// OWN-WORLD: White surfaces, neutral ink, and the existing Meurah blue for actions and citations.
/// STORY: Ask, watch the answer arrive, then open its numbered page references.
/// FIRST VIEWPORT: Meurah bar, concise welcome and examples, then a composer anchored above navigation.
/// FORM: Native Android chat with source sheets and adaptive rail on wide screens.
void main() => runApp(const MeurahApp());

const _accent = Color(0xFF2563EB);
const _ink = Color(0xFF111827);
const _inkSoft = Color(0xFF4B5563);
const _inkFaint = Color(0xFF6B7280);
const _line = Color(0xFFE5E7EB);
const _surfaceTwo = Color(0xFFF4F4F5);
const _danger = Color(0xFFB91C1C);
const _dangerWash = Color(0xFFFEF2F2);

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
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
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

class _MeurahHomeState extends State<MeurahHome> {
  final _api = MeurahApi();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final List<ChatMessage> _messages = [];
  List<ConversationSummary> _conversations = [];
  AuthConfig? _authConfig;
  MeurahUser? _user;
  String? _conversationId;
  String _conversationTitle = '';
  String? _connectionIssue;
  String? _saveIssue;
  Completer<void>? _abort;
  int _selectedTab = 0;
  bool _sending = false;
  bool _loadingHistory = false;
  bool _signingIn = false;
  bool _googleInitialized = false;

  bool get _googleAvailable => _authConfig?.enabled == true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _api.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final config = await _api.fetchAuthConfig();
      if (mounted) setState(() => _authConfig = config);
      final user = await _api.restoreSession();
      if (!mounted) return;
      setState(() {
        _user = user;
        _connectionIssue = null;
      });
      if (user != null) await _refreshHistory(silent: true);
    } catch (error) {
      if (mounted) setState(() => _connectionIssue = error.toString());
    }
  }

  Future<void> _refreshHistory({bool silent = false}) async {
    if (_user == null) return;
    setState(() => _loadingHistory = true);
    try {
      final conversations = await _api.listConversations();
      if (mounted) setState(() => _conversations = conversations);
    } catch (error) {
      if (!silent) _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _signIn() async {
    final config = _authConfig;
    if (config?.enabled != true) {
      _showMessage('Login Google belum diaktifkan pada layanan ini.');
      return;
    }
    setState(() => _signingIn = true);
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(
          serverClientId: config!.googleClientId,
        );
        _googleInitialized = true;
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
      if (!mounted) return;
      setState(() {
        _user = user;
        _connectionIssue = null;
      });
      await _refreshHistory(silent: true);
      if (_messages.isNotEmpty) await _saveCurrentConversation(silent: true);
      _showMessage('Masuk sebagai ${user.email}.');
    } catch (error) {
      if (!error.toString().toLowerCase().contains('canceled')) {
        _showMessage(error.toString());
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await _api.logout();
      await GoogleSignIn.instance.signOut();
      if (!mounted) return;
      setState(() {
        _user = null;
        _conversations = [];
        _saveIssue = null;
      });
      _showMessage('Anda sudah keluar.');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  void _newConversation() {
    if (_sending) return;
    setState(() {
      _messages.clear();
      _conversationId = null;
      _conversationTitle = '';
      _saveIssue = null;
      _selectedTab = 0;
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
      _selectedTab = 0;
      if (retry) {
        answer
          ..content = ''
          ..sources = []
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
        abortTrigger: abort.future,
        onSources: (sources, messageId) {
          if (!mounted) return;
          setState(() {
            answer
              ..sources = sources
              ..messageId = messageId
              ..searching = false;
          });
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
    if (receivedDone && answer.error == null && !answer.stopped) {
      await _saveCurrentConversation(silent: true);
      if (mounted && _user != null) await _refreshHistory(silent: true);
    }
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
    setState(() => _loadingHistory = true);
    try {
      final conversation = await _api.getConversation(summary.id);
      if (!mounted) return;
      setState(() {
        _conversationId = conversation.id;
        _conversationTitle = conversation.title;
        _messages
          ..clear()
          ..addAll(conversation.messages);
        _selectedTab = 0;
      });
      _scrollToEnd();
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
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

  Future<void> _showAccountSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_user case final user?) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _Avatar(name: user.name ?? user.email),
                title: Text(user.name ?? 'Akun Meurah'),
                subtitle: Text(user.email),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Keluar'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _signOut();
                },
              ),
            ] else ...[
              Text(
                'Riwayat percakapan',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Masuk dengan Google untuk menyimpan percakapan dan membukanya lagi kapan saja.',
                style: TextStyle(color: _inkSoft, height: 1.5),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _signingIn || !_googleAvailable
                    ? null
                    : () async {
                        await _signIn();
                        if (sheetContext.mounted && _user != null) {
                          Navigator.pop(sheetContext);
                        }
                      },
                icon: _signingIn
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.account_circle_outlined),
                label: Text(
                  _authConfig?.enabled == true
                      ? 'Lanjutkan dengan Google'
                      : 'Login belum tersedia',
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Meurah adalah alat bantu pencarian informasi, bukan sumber resmi kampus. Periksa dokumen rujukan sebelum bertindak.',
              style: TextStyle(color: _inkFaint, fontSize: 12, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  void _showSources(ChatMessage message, {int? focusIndex}) {
    if (message.sources.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_outlined, color: _inkSoft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sumber jawaban',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    '${message.sources.length}',
                    style: const TextStyle(color: _inkFaint),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Angka pada jawaban merujuk ke daftar ini.',
                style: TextStyle(color: _inkSoft),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: message.sources.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final source = message.sources[index];
                  return Card.outlined(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      initiallyExpanded: index == focusIndex,
                      leading: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: _accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      title: Text(
                        source.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('hlm. ${source.page}'),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _surfaceTwo,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            source.excerpt,
                            style: const TextStyle(
                              color: _inkSoft,
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _citationMarkdown(ChatMessage message) {
    var text = message.content;
    for (var index = 0; index < message.sources.length; index++) {
      final source = message.sources[index];
      final citation = RegExp(
        r'\[' +
            RegExp.escape(source.title) +
            r',\s*hlm\.\s*' +
            source.page.toString() +
            r'\]',
        caseSensitive: false,
      );
      text = text.replaceAllMapped(
        citation,
        (_) => '[${index + 1}](meurahcite:${index + 1})',
      );
    }
    return text;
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final expanded = constraints.maxWidth >= 720;
          return Scaffold(
            appBar: AppBar(
              leading: expanded
                  ? null
                  : IconButton(
                      tooltip: _selectedTab == 0
                          ? 'Buka riwayat'
                          : 'Kembali ke chat',
                      onPressed: () {
                        if (_selectedTab == 0) {
                          setState(() => _selectedTab = 1);
                          unawaited(_refreshHistory(silent: true));
                        } else {
                          setState(() => _selectedTab = 0);
                        }
                      },
                      icon: Icon(
                        _selectedTab == 0
                            ? Icons.menu_rounded
                            : Icons.arrow_back_rounded,
                      ),
                    ),
              title: _selectedTab == 0
                  ? _conversationTitle.isEmpty
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _MeurahMark(size: 22),
                              SizedBox(width: 8),
                              Text('Meurah'),
                            ],
                          )
                        : Text(
                            _conversationTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                  : const Text('Riwayat'),
              actions: [
                if (_connectionIssue != null)
                  Tooltip(
                    message: 'Layanan belum tersambung',
                    child: IconButton(
                      onPressed: _bootstrap,
                      icon: const Icon(Icons.cloud_off_outlined),
                    ),
                  ),
                if (_selectedTab == 0)
                  IconButton(
                    tooltip: 'Percakapan baru',
                    onPressed: _sending ? null : _newConversation,
                    icon: const Icon(Icons.add_rounded),
                  )
                else
                  IconButton(
                    tooltip: 'Muat ulang riwayat',
                    onPressed: _loadingHistory ? null : () => _refreshHistory(),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: _user == null ? 'Masuk atau akun' : 'Akun',
                  onPressed: _showAccountSheet,
                  icon: _AvatarIcon(user: _user),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: expanded
                ? SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedTab,
                          onDestinationSelected: (index) =>
                              setState(() => _selectedTab = index),
                          labelType: NavigationRailLabelType.all,
                          leading: const Padding(
                            padding: EdgeInsets.only(bottom: 20),
                            child: _MeurahMark(size: 30),
                          ),
                          destinations: const [
                            NavigationRailDestination(
                              icon: Icon(Icons.chat_bubble_outline_rounded),
                              selectedIcon: Icon(Icons.chat_bubble_rounded),
                              label: Text('Tanya'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.history_rounded),
                              label: Text('Riwayat'),
                            ),
                          ],
                        ),
                        const VerticalDivider(width: 1, thickness: 1),
                        Expanded(child: _activePage()),
                      ],
                    ),
                  )
                : SafeArea(top: false, child: _activePage()),
          );
        },
      ),
    );
  }

  Widget _activePage() => _selectedTab == 0 ? _chatPage() : _historyPage();

  Widget _chatPage() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? _welcome()
              : ListView.builder(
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Apa yang ingin kamu ketahui?',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: _ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tanya soal akademik. Jawaban bersumber dari dokumen resmi kampus.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _inkSoft, height: 1.55),
              ),
              const SizedBox(height: 24),
              ...examples.map(
                (example) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: _line),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _sending ? null : () => _ask(example),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                example,
                                style: const TextStyle(
                                  color: _inkSoft,
                                  fontSize: 14,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: _inkFaint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
          if (_messages.isNotEmpty)
            Row(
              children: [
                Icon(
                  _user == null
                      ? Icons.schedule_rounded
                      : Icons.cloud_done_outlined,
                  size: 16,
                  color: _inkFaint,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _saveIssue ??
                        (_user == null
                            ? 'Tanpa masuk, percakapan ini tidak disimpan.'
                            : 'Percakapan tersimpan di akun Anda.'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _saveIssue == null ? _inkFaint : _danger,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (_user == null && _authConfig?.enabled == true)
                  TextButton(
                    onPressed: _showAccountSheet,
                    child: const Text('Masuk'),
                  ),
              ],
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 6),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 500,
                    enabled: !_sending,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Tanya soal akademik…',
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(vertical: 9),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (canSend && !_sending) _ask(_input.text);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: _sending ? 'Hentikan jawaban' : 'Kirim pertanyaan',
                  onPressed: _sending
                      ? _stopAnswer
                      : canSend
                      ? () => _ask(_input.text)
                      : null,
                  style: IconButton.styleFrom(
                    backgroundColor: _sending ? _ink : _accent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _surfaceTwo,
                    disabledForegroundColor: _inkFaint,
                    minimumSize: const Size(48, 48),
                  ),
                  icon: Icon(
                    _sending ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Jawaban dapat keliru — periksa rujukan halaman sebelum bertindak.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _inkFaint, fontSize: 11, height: 1.35),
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
                SizedBox.square(
                  dimension: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  message.searching ? 'Menelusuri dokumen…' : 'Menulis…',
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
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: _inkFaint,
                      ),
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
                  const SizedBox(height: 8),
                  const Text(
                    'Coba topik yang lebih spesifik seperti KRS, cuti, UKT, atau kalender akademik.',
                    style: TextStyle(
                      color: _inkFaint,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            )
          else if (message.content.isNotEmpty)
            MarkdownBody(
              data: _citationMarkdown(message),
              selectable: true,
              softLineBreak: true,
              styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                  .copyWith(
                    p: const TextStyle(color: _ink, fontSize: 15, height: 1.7),
                    h1: const TextStyle(
                      color: _ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                    h2: const TextStyle(
                      color: _ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                    h3: const TextStyle(
                      color: _ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                    code: const TextStyle(
                      color: _ink,
                      backgroundColor: _surfaceTwo,
                      fontFamily: 'monospace',
                    ),
                    blockquote: const TextStyle(color: _inkSoft, height: 1.55),
                  ),
              onTapLink: (text, href, title) async {
                if (href == null) return;
                final uri = Uri.tryParse(href);
                if (uri?.scheme == 'meurahcite') {
                  final index = int.tryParse(uri!.path);
                  if (index != null &&
                      index > 0 &&
                      index <= message.sources.length) {
                    _showSources(message, focusIndex: index - 1);
                  }
                  return;
                }
                if (uri != null) {
                  try {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (_) {
                    _showMessage('Tautan tidak dapat dibuka.');
                  }
                }
              },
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
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ),
          if (!message.streaming && message.stopped)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _ask(question, retry: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ),
          if (!message.streaming &&
              message.error == null &&
              !message.stopped &&
              message.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                children: [
                  if (message.sources.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _showSources(message),
                      icon: const Icon(Icons.menu_book_outlined, size: 17),
                      label: Text('Sumber · ${message.sources.length}'),
                      style: TextButton.styleFrom(foregroundColor: _inkFaint),
                    ),
                  IconButton(
                    tooltip: 'Salin jawaban',
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: message.content),
                      );
                      _showMessage('Jawaban disalin.');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    color: _inkFaint,
                  ),
                  if (message.messageId != null) ...[
                    IconButton(
                      tooltip: 'Jawaban berguna',
                      onPressed: message.feedback == null
                          ? () => _rateAnswer(message, 'up')
                          : null,
                      color: message.feedback == 'up' ? _accent : _inkFaint,
                      icon: const Icon(Icons.thumb_up_outlined, size: 18),
                    ),
                    IconButton(
                      tooltip: 'Jawaban kurang berguna',
                      onPressed: message.feedback == null
                          ? () => _rateAnswer(message, 'down')
                          : null,
                      color: message.feedback == 'down' ? _danger : _inkFaint,
                      icon: const Icon(Icons.thumb_down_outlined, size: 18),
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
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );

  Widget _historyPage() {
    if (_user == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.history_rounded, size: 34, color: _inkFaint),
                const SizedBox(height: 14),
                Text(
                  'Riwayat percakapan',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Masuk dengan Google untuk membuka percakapan tersimpan. Tanpa masuk, percakapan hanya ada di perangkat sampai aplikasi ditutup.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _inkSoft, height: 1.55),
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _googleAvailable ? _signIn : null,
                  icon: const Icon(Icons.account_circle_outlined),
                  label: const Text('Lanjutkan dengan Google'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_loadingHistory && _conversations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_conversations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 32,
                color: _inkFaint,
              ),
              SizedBox(height: 12),
              Text('Belum ada riwayat'),
              SizedBox(height: 6),
              Text(
                'Percakapan yang Anda mulai setelah masuk akan tersimpan di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _inkFaint, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshHistory,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _conversations.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final conversation = _conversations[index];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 4,
            ),
            leading: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: _inkSoft,
            ),
            title: Text(
              conversation.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${conversation.messageCount} pesan · ${_relativeDate(conversation.updatedAt)}',
            ),
            trailing: IconButton(
              tooltip: 'Hapus percakapan',
              onPressed: () => _deleteConversation(conversation),
              icon: const Icon(Icons.delete_outline_rounded),
              color: _inkFaint,
            ),
            onTap: _loadingHistory
                ? null
                : () => _openConversation(conversation),
          );
        },
      ),
    );
  }

  String _relativeDate(double timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      (timestamp * 1000).round(),
    );
    final today = DateTime.now();
    final day = DateTime(date.year, date.month, date.day);
    final currentDay = DateTime(today.year, today.month, today.day);
    if (day == currentDay) return 'Hari ini';
    if (day == currentDay.subtract(const Duration(days: 1))) return 'Kemarin';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _AvatarIcon extends StatelessWidget {
  const _AvatarIcon({required this.user});
  final MeurahUser? user;

  @override
  Widget build(BuildContext context) => user == null
      ? const Icon(Icons.account_circle_outlined)
      : _Avatar(name: user!.name ?? user!.email);
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return CircleAvatar(
      backgroundColor: _surfaceTwo,
      foregroundColor: _inkSoft,
      child: Text(initials.isEmpty ? '?' : initials),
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
