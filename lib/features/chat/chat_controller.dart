import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../meurah_api.dart';
import 'history_turns.dart';

/// State percakapan aktif: pesan, stream jawaban, abort, dan penyimpanan.
///
/// Sengaja tidak memegang widget: fokus, scroll, dan snackbar tetap di
/// halaman supaya controller bisa diuji tanpa pohon widget.
class ChatController extends ChangeNotifier {
  ChatController(this._api);

  final MeurahApi _api;

  final List<ChatMessage> messages = [];
  String? conversationId;
  String conversationTitle = '';
  String? saveIssue;
  bool sending = false;

  /// Isi percakapan dari riwayat sedang diambil.
  bool opening = false;

  /// Diisi halaman saat pengguna masuk; penyimpanan hanya untuk akun.
  bool Function() signedIn = () => false;

  /// Dipanggil setelah jawaban selesai untuk menyegarkan riwayat.
  Future<void> Function()? onAnswerFinished;

  /// Dipanggil setelah pesan berubah untuk menggulir ke ujung.
  VoidCallback? onMessagesChanged;

  /// Saluran pesan singkat untuk kegagalan yang tak punya tempat sendiri.
  void Function(String message)? onError;

  /// Pertanyaan diterima bila cukup panjang dan tidak ada jawaban berjalan.
  bool canAsk(String raw) {
    final question = raw.trim();
    return question.length >= 2 && !sending;
  }

  Completer<void>? _abort;

  /// Naik setiap reset/open baru; hasil jaringan yang token-nya basi dibuang.
  int _openToken = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Kosongkan percakapan aktif dan batalkan stream yang berjalan.
  void reset() {
    _openToken++;
    opening = false;
    final abort = _abort;
    if (abort != null && !abort.isCompleted) abort.complete();
    _abort = null;
    messages.clear();
    conversationId = null;
    conversationTitle = '';
    saveIssue = null;
    sending = false;
    _notify();
  }

  String _newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> ask(String rawQuestion, {bool retry = false}) async {
    final question = rawQuestion.trim();
    if (question.length < 2 || sending) return;

    final userIndex = retry
        ? messages.lastIndexWhere((message) => message.isUser)
        : messages.length;
    if (retry &&
        (userIndex < 0 ||
            userIndex + 1 >= messages.length ||
            messages[userIndex + 1].isUser)) {
      return;
    }
    final answer = retry
        ? messages[userIndex + 1]
        : ChatMessage(
            role: 'assistant',
            content: '',
            streaming: true,
            searching: true,
          );
    if (retry) {
      answer
        ..content = ''
        ..grounded = null
        ..messageId = null
        ..error = null
        ..searching = true
        ..stopped = false;
    } else {
      conversationId ??= _newId();
      if (messages.isEmpty) conversationTitle = question;
      messages.add(ChatMessage(role: 'user', content: question));
      messages.add(answer);
    }
    answer.streaming = true;
    sending = true;
    saveIssue = null;
    _notify();
    onMessagesChanged?.call();
    await _streamAnswer(question, userIndex, answer);
  }

  Future<void> _streamAnswer(
    String question,
    int userIndex,
    ChatMessage answer,
  ) async {
    final previousMessages = messages.take(userIndex).toList();
    final abort = Completer<void>();
    _abort = abort;
    var receivedDone = false;
    try {
      await _api.streamChat(
        question: question,
        previousQuestion: previousQuestionFrom(previousMessages),
        history: historyTurnsFrom(previousMessages),
        conversationId: conversationId,
        abortTrigger: abort.future,
        onOpen: () async {
          if (!_disposed && signedIn()) await onAnswerFinished?.call();
        },
        onMeta: (meta) {
          answer.searching = false;
          final messageId = meta['message_id'];
          if (messageId is String) answer.messageId = messageId;
          _notify();
        },
        onDelta: (text) {
          answer
            ..searching = false
            ..content = answer.content + text;
          _notify();
          onMessagesChanged?.call();
        },
        onDone: (grounded, messageId) {
          receivedDone = true;
          answer
            ..grounded = grounded
            ..messageId = messageId;
          _notify();
        },
        onError: (message) {
          answer.error = message;
          _notify();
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
      answer
        ..streaming = false
        ..searching = false;
      sending = false;
      _notify();
      // Selesai: tombol feedback & catatan baru muncul sehingga konten
      // tumbuh — halaman perlu scroll lagi ke dasar (bukan hanya _notify).
      onMessagesChanged?.call();
    }
    // Simpan juga saat gagal atau dihentikan: backend sudah mencatat
    // pertanyaan sejak awal, dan jawaban parsial tetap berguna di riwayat.
    await saveCurrentConversation(silent: true);
    if (!_disposed && signedIn()) await onAnswerFinished?.call();
  }

  void stopAnswer() {
    final abort = _abort;
    if (abort == null || abort.isCompleted) return;
    final answer = messages.isNotEmpty ? messages.last : null;
    if (answer != null && !answer.isUser) {
      answer
        ..stopped = true
        ..streaming = false;
    }
    abort.complete();
    _notify();
  }

  Future<void> saveCurrentConversation({bool silent = false}) async {
    final id = conversationId;
    if (!signedIn() ||
        id == null ||
        messages.isEmpty ||
        messages.any((message) => message.streaming)) {
      return;
    }
    try {
      await _api.saveConversation(id, conversationTitle, messages);
      saveIssue = null;
      _notify();
    } catch (error) {
      saveIssue = error.toString();
      _notify();
      if (!silent) onError?.call(error.toString());
    }
  }

  Future<void> open(ConversationSummary summary) async {
    if (sending) return;
    final token = ++_openToken;
    // Judul langsung berganti saat baris riwayat ditekan, bukan menunggu
    // isi percakapan selesai diambil dari server.
    final previousTitle = conversationTitle;
    final previousId = conversationId;
    conversationTitle = summary.title;
    opening = true;
    _notify();
    try {
      final conversation = await _api.getConversation(summary.id);
      // "Percakapan baru" ditekan selama permintaan ini: hasilnya basi.
      if (token != _openToken) return;
      conversationId = conversation.id;
      conversationTitle = conversation.title;
      messages
        ..clear()
        ..addAll(conversation.messages);
      onMessagesChanged?.call();
    } catch (error) {
      if (token != _openToken) return;
      conversationTitle = previousTitle;
      conversationId = previousId;
      onError?.call(error.toString());
    } finally {
      if (token == _openToken) {
        opening = false;
        _notify();
      }
    }
  }

  Future<void> delete(ConversationSummary summary) async {
    await _api.deleteConversation(summary.id);
    if (conversationId == summary.id) {
      messages.clear();
      conversationId = null;
      conversationTitle = '';
    }
    _notify();
  }

  Future<void> rate(ChatMessage message, String rating) async {
    final id = message.messageId;
    if (id == null || message.feedback != null) return;
    try {
      await _api.submitFeedback(rating: rating);
      message.feedback = rating;
      _notify();
    } catch (error) {
      onError?.call(error.toString());
    }
  }
}
