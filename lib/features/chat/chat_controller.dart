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

  /// Galat pengiriman terakhir (jawaban gagal total) secara global,
  /// lintas percakapan: ditampilkan banner di atas kolom input di
  /// layar chat mana pun sampai pengiriman baru dimulai/di-dismiss.
  String? promptError;

  /// Nomor urut galat global; berubah setiap galat baru masuk/bersih
  /// sehingga banner yang sudah ditutup muncul lagi untuk galat baru.
  int promptErrorSeq = 0;

  /// Status koneksi menurut halaman (bootstrap/stream). Banner galat
  /// jaringan tidak ditampilkan/dipulihkan selama online.
  bool online = true;

  static bool _isNetworkMessage(String message) =>
      message.contains('Tidak ada koneksi') ||
      message.contains('terlalu lama merespons');

  /// Kabar status koneksi dari halaman. Saat kembali online, banner
  /// galat jaringan dibersihkan otomatis (retry di bubble tetap ada)
  /// dan penyimpanan percakapan yang gagal sebelumnya dicoba lagi —
  /// teks galat simpan yang tertinggal ikut hilang bila berhasil.
  void setOnline(bool value) {
    online = value;
    if (!value) return;
    final error = promptError;
    if (error != null && _isNetworkMessage(error)) {
      promptError = null;
      promptErrorSeq++;
      _notify();
    }
    if (saveIssue != null) {
      unawaited(saveCurrentConversation(silent: true));
    }
  }

  /// Isi percakapan dari riwayat sedang diambil.
  bool opening = false;

  /// Diisi halaman saat pengguna masuk; penyimpanan hanya untuk akun.
  bool Function() signedIn = () => false;

  /// Kunci cache per akun (surel); kosong berarti tanpa cache (tamu).
  String? Function() cacheUserKey = () => null;

  /// Dipanggil setelah jawaban selesai untuk menyegarkan riwayat.
  Future<void> Function()? onAnswerFinished;

  /// Dipanggil saat stream jawaban terbuka (server terjangkau):
  /// halaman membersihkan indikator koneksi usang dari bootstrap.
  VoidCallback? onConnected;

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

  /// ID pesan yang ratingnya sedang dikirim; cegah ketukan dobel.
  final Set<String> _ratingPending = {};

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
    unawaited(_api.forgetLastConversation());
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
    promptError = null;
    promptErrorSeq++;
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
    Completer<void>? abort;
    var receivedDone = false;
    try {
      for (var attempt = 1; attempt <= 2; attempt++) {
        abort = Completer<void>();
        _abort = abort;
        receivedDone = false;
        try {
          await _api.streamChat(
            question: question,
            previousQuestion: previousQuestionFrom(previousMessages),
            history: historyTurnsFrom(previousMessages),
            conversationId: conversationId,
            abortTrigger: abort.future,
            onOpen: () async {
              if (!_disposed) onConnected?.call();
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
              answer.error = friendlyErrorMessage(message);
              _notify();
            },
          );
          if (!receivedDone && answer.error == null && !answer.stopped) {
            answer.error =
                'Jawaban terputus karena gangguan teknis. Coba lagi.';
          }
        } catch (error) {
          if (!answer.stopped) {
            answer.error = friendlyErrorMessage(error);
          }
        }
        // Galat jaringan sebelum delta pertama: koneksi bisa jadi baru
        // pulih tepat sebelum kirim (DNS/route belum siap) — coba sekali
        // lagi setelah jeda singkat, bukan langsung menyerah.
        final networkFailed =
            !answer.stopped &&
            !receivedDone &&
            answer.content.isEmpty &&
            answer.error != null &&
            answer.error!.contains('Tidak ada koneksi');
        if (!networkFailed || attempt >= 2 || abort.isCompleted) break;
        answer.error = null;
        answer.searching = true;
        _notify();
        await Future.any<void>([
          Future<void>.delayed(const Duration(milliseconds: 900)),
          abort.future,
        ]);
        if (abort.isCompleted) break;
      }
    } finally {
      if (identical(_abort, abort)) _abort = null;
      answer
        ..streaming = false
        ..searching = false;
      sending = false;
      // Gagal total: galat menjadi banner global (lintas percakapan).
      if (!answer.stopped && answer.error != null && answer.content.isEmpty) {
        promptError = answer.error;
        promptErrorSeq++;
      }
      _notify();
      // Selesai: tombol feedback & catatan baru muncul sehingga konten
      // tumbuh — halaman perlu scroll lagi ke dasar (bukan hanya _notify).
      onMessagesChanged?.call();
    }
    // Simpan juga saat gagal atau dihentikan: backend sudah mencatat
    // pertanyaan sejak awal, dan jawaban parsial tetap berguna di riwayat.
    await saveCurrentConversation(silent: true);
    await _cacheCurrent();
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

  /// Simpan isi percakapan aktif ke cache lokal (hanya saat masuk) dan
  /// ingat sebagai percakapan terakhir untuk dibuka saat aplikasi dibuka.
  Future<void> _cacheCurrent() async {
    final key = cacheUserKey();
    final id = conversationId;
    if (key == null || id == null || messages.isEmpty) return;
    await _api.writeConversationCache(key, id, conversationTitle, messages);
    await _api.rememberLastConversation(id);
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
      saveIssue = friendlyErrorMessage(error);
      // Satu permukaan galat: kegagalan simpan masuk ke banner global
      // yang sama (bukan teks terpisah di atas composer), selama tidak
      // ada galat kirim yang sedang tampil.
      if (promptError == null) {
        promptError = saveIssue;
        promptErrorSeq++;
      }
      _notify();
      if (!silent) onError?.call(friendlyErrorMessage(error));
    }
  }

  /// Pasangan gagal di ujung daftar (dari cache/server) menghidupkan
  /// kembali banner global dengan teks yang sama; tidak pernah
  /// membersihkan galat global milik percakapan lain.
  void _syncPromptErrorFromMessages() {
    if (messages.length < 2) return;
    final last = messages.last;
    final prev = messages[messages.length - 2];
    if (prev.isUser &&
        !last.isUser &&
        last.error != null &&
        last.content.isEmpty &&
        !last.streaming &&
        promptError != last.error &&
        !(online && _isNetworkMessage(last.error!))) {
      promptError = last.error;
      promptErrorSeq++;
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
    // Cache-first: bila isi percakapan ini pernah dimuat, tampilkan
    // seketika lalu segarkan dari server di latar belakang.
    final cacheKey = cacheUserKey();
    StoredConversation? cached;
    if (cacheKey != null) {
      cached = await _api.readConversationCache(cacheKey, summary.id);
    }
    if (token != _openToken) return;
    if (cached != null) {
      conversationId = cached.id;
      conversationTitle = cached.title;
      messages
        ..clear()
        ..addAll(cached.messages);
      opening = false;
      _notify();
      onMessagesChanged?.call();
    } else {
      opening = true;
      _notify();
    }
    // Pasangan gagal di ujung cache (prompt offline + jawaban error)
    // belum tentu ada di server: pertahankan agar bisa di-retry setelah
    // penyegaran server, selama server belum memuat prompt yang sama.
    List<ChatMessage>? failedPair;
    if (cached != null && messages.length >= 2) {
      final last = messages.last;
      final prev = messages[messages.length - 2];
      if (prev.isUser &&
          !last.isUser &&
          last.error != null &&
          last.content.isEmpty &&
          !last.streaming) {
        failedPair = [prev, last];
      }
    }
    try {
      final conversation = await _api.getConversation(summary.id);
      // "Percakapan baru" ditekan selama permintaan ini: hasilnya basi.
      if (token != _openToken) return;
      conversationId = conversation.id;
      conversationTitle = conversation.title;
      messages
        ..clear()
        ..addAll(conversation.messages);
      if (failedPair != null) {
        // Server mungkin sudah memuat prompt yang sama di ujung (prompt
        // tercatat saat stream dimulai, jawaban errornya tidak ikut).
        // Jangan dobel dan jangan menghilangkan status gagalnya:
        // pertahankan bubble server, pasang kembali jawaban error lokal.
        final server = conversation.messages;
        final prompt = failedPair.first;
        ChatMessage? serverAnswer;
        var serverHasPrompt = false;
        if (server.isNotEmpty &&
            server.last.isUser &&
            server.last.content == prompt.content) {
          serverHasPrompt = true;
        } else if (server.length >= 2 &&
            server[server.length - 2].isUser &&
            server[server.length - 2].content == prompt.content &&
            !server.last.isUser) {
          serverHasPrompt = true;
          serverAnswer = server.last;
        }
        if (!serverHasPrompt) {
          messages.addAll(failedPair);
        } else if (serverAnswer == null) {
          messages.add(failedPair.last);
        } else if (serverAnswer.content.isEmpty && serverAnswer.error == null) {
          serverAnswer.error = failedPair.last.error;
        }
      }
      opening = false;
      if (cacheKey != null) {
        unawaited(
          _api.writeConversationCache(
            cacheKey,
            conversation.id,
            conversation.title,
            List<ChatMessage>.of(messages),
          ),
        );
        unawaited(_api.rememberLastConversation(summary.id));
      }
      onMessagesChanged?.call();
    } catch (error) {
      if (token != _openToken) return;
      // Dengan cache, konten tetap tampil apa adanya (offline-ready);
      // tanpa cache, kembalikan keadaan sebelumnya seperti semula.
      if (cached == null) {
        conversationTitle = previousTitle;
        conversationId = previousId;
        onError?.call(friendlyErrorMessage(error));
      }
    } finally {
      if (token == _openToken) {
        opening = false;
        _syncPromptErrorFromMessages();
        _notify();
      }
    }
  }

  Future<void> delete(ConversationSummary summary) async {
    try {
      await _api.deleteConversation(summary.id);
    } catch (error) {
      // Percakapan lokal-only (belum ada di server) sah dihapus dari
      // cache; kegagalan lain (mis. offline) tetap diteruskan.
      if (!friendlyErrorMessage(error).contains('tidak ditemukan')) {
        rethrow;
      }
    }
    final key = cacheUserKey();
    if (key != null) {
      unawaited(_api.deleteConversationCache(key, summary.id));
    }
    if (await _api.lastConversationId() == summary.id) {
      unawaited(_api.forgetLastConversation());
    }
    if (conversationId == summary.id) {
      messages.clear();
      conversationId = null;
      conversationTitle = '';
    }
    _notify();
  }

  Future<void> rate(ChatMessage message, String rating) async {
    final id = message.messageId;
    if (id == null || _ratingPending.contains(id)) return;
    // Ketuk yang sama = tarik penilaian; ketuk lawan = beralih.
    final target = message.feedback == rating ? null : rating;
    final previous = message.feedback;
    message.feedback = target;
    _ratingPending.add(id);
    _notify();
    try {
      await _api.submitFeedback(rating: target, messageId: id);
      unawaited(_cacheCurrent());
    } catch (error) {
      message.feedback = previous;
      _notify();
      onError?.call(friendlyErrorMessage(error));
    } finally {
      _ratingPending.remove(id);
    }
  }
}
