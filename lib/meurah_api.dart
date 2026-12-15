import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const _apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api-meurah.ghiyatsa.web.id/api',
);

class MeurahApi {
  MeurahApi({http.Client? client}) : _client = client ?? http.Client();

  static const _sessionKey = 'meurah_session_cookie';
  static const _cookieName = 'meurah_session';
  static const _guestKey = 'meurah_guest_cookie';
  static const _guestName = 'meurah_guest';
  static const _historyCachePrefix = 'meurah_history_';
  static const _requestTimeout = Duration(seconds: 30);
  static const _streamIdleTimeout = Duration(seconds: 150);
  final http.Client _client;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _cookie;
  String? _guestCookie;

  void dispose() => _client.close();

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse(_apiBaseUrl);
    if (!base.hasAuthority ||
        base.host.isEmpty ||
        !{'http', 'https'}.contains(base.scheme) ||
        (kReleaseMode && base.scheme != 'https')) {
      throw const MeurahApiException(
        'Alamat API harus valid dan menggunakan HTTPS.',
      );
    }
    final basePath = base.path.replaceFirst(RegExp(r'/+$'), '');
    final suffix = path.startsWith('/') ? path : '/$path';
    return base.replace(
      path: '$basePath$suffix',
      queryParameters: query,
      fragment: null,
    );
  }

  Future<T> _withTimeout<T>(Future<T> request) => request.timeout(
    _requestTimeout,
    onTimeout: () => throw const MeurahApiException(
      'Layanan terlalu lama merespons. Periksa koneksi lalu coba lagi.',
    ),
  );

  Map<String, String> _headers({bool json = false}) {
    final cookies = [_cookie, _guestCookie].whereType<String>().join('; ');
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (cookies.isNotEmpty) 'Cookie': cookies,
    };
  }

  /// Ambil cookie bernama [name] dari header Set-Cookie.
  ///
  /// `package:http` menggabung beberapa Set-Cookie dengan koma, padahal
  /// atribut `Expires` juga mengandung koma; jadi yang memisahkan hanya koma
  /// yang diikuti pasangan nama=nilai.
  @visibleForTesting
  static String? cookieNamed(String? header, String name) {
    if (header == null) return null;
    for (final part in header.split(RegExp(r',\s*(?=[^;,=]+=)'))) {
      final cookie = part.split(';').first.trim();
      if (cookie.startsWith('$name=')) return cookie;
    }
    return null;
  }

  /// Simpan cookie tamu dari respons agar kuota perangkat tidak direset
  /// setiap permintaan (server menerbitkannya sekali per peramban).
  Future<void> _captureGuestCookie(http.BaseResponse response) async {
    final cookie = cookieNamed(response.headers['set-cookie'], _guestName);
    if (cookie == null) return;
    _guestCookie = cookie;
    await _storage.write(key: _guestKey, value: cookie);
  }

  Future<dynamic> _readJson(http.Response response, String fallback) async {
    dynamic payload;
    try {
      payload = jsonDecode(response.body);
    } on FormatException {
      payload = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = payload is Map ? payload['detail'] : null;
      throw MeurahApiException(
        detail is String && detail.isNotEmpty ? detail : fallback,
      );
    }
    return payload;
  }

  Future<AuthConfig> fetchAuthConfig() async {
    final response = await _withTimeout(_client.get(_uri('/auth/config')));
    final json = await _readJson(response, 'Gagal memuat konfigurasi masuk.');
    return AuthConfig.fromJson(json as Map<String, dynamic>);
  }

  Future<AppUpdateInfo?> fetchAppUpdateInfo(
    String currentVersion, {
    String? abi,
  }) async {
    final query = <String, String>{
      'version': currentVersion,
      if (abi != null && abi.isNotEmpty) 'abi': abi,
    };
    final response = await _withTimeout(
      _client.get(_uri('/app/update', query)),
    );
    final json = await _readJson(response, 'Gagal memeriksa pembaruan.');
    final update = json['update'];
    if (update is! Map) return null;
    return AppUpdateInfo.fromJson(Map<String, dynamic>.from(update));
  }

  /// Pulihkan akun dari cookie tersimpan.
  ///
  /// Hanya penolakan tegas server (401/403) yang menghapus cookie; kegagalan
  /// jaringan atau server 5xx membiarkannya, supaya sesi tidak hilang hanya
  /// karena sinyal buruk.
  Future<MeurahUser?> restoreSession() async {
    _cookie = await _storage.read(key: _sessionKey);
    _guestCookie = await _storage.read(key: _guestKey);
    if (_cookie == null) return null;
    final response = await _withTimeout(
      _client.get(_uri('/auth/me'), headers: _headers()),
    );
    if (response.statusCode == 401 || response.statusCode == 403) {
      await clearSession();
      return null;
    }
    if (response.statusCode >= 500) return null;
    final json = await _readJson(response, 'Gagal memeriksa sesi.');
    if (json['authenticated'] != true || json['user'] is! Map) return null;
    return MeurahUser.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<MeurahUser> loginWithGoogle(String credential) async {
    final response = await _withTimeout(
      _client.post(
        _uri('/auth/google'),
        headers: _headers(json: true),
        body: jsonEncode({'credential': credential}),
      ),
    );
    final json = await _readJson(response, 'Masuk dengan Google gagal.');
    final cookie = cookieNamed(response.headers['set-cookie'], _cookieName);
    if (cookie == null) {
      throw const MeurahApiException('Sesi masuk tidak diterima. Coba lagi.');
    }
    _cookie = cookie;
    await _storage.write(key: _sessionKey, value: cookie);
    return MeurahUser.fromJson(json as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _withTimeout(
        _client.post(_uri('/auth/logout'), headers: _headers()),
      );
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() async {
    _cookie = null;
    await _storage.delete(key: _sessionKey);
  }

  /// Daftar riwayat akun. [limit] membatasi ke percakapan terbaru supaya
  /// pembukaan aplikasi tidak menarik seluruh riwayat sekaligus.
  Future<List<ConversationSummary>> listConversations({int? limit}) async {
    final response = await _withTimeout(
      _client.get(
        _uri('/conversations', limit == null ? null : {'limit': '$limit'}),
        headers: _headers(),
      ),
    );
    final json = await _readJson(response, 'Gagal memuat riwayat.');
    return (json['conversations'] as List)
        .map(
          (item) => ConversationSummary.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// Cache daftar riwayat per akun (JSON ringkas) agar panel langsung terisi
  /// saat aplikasi dibuka tanpa menunggu jaringan.
  Future<List<ConversationSummary>?> readHistoryCache(String userKey) async {
    final raw = await _storage.read(key: '$_historyCachePrefix$userKey');
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as List)
          .map(
            (item) => ConversationSummary.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on Object {
      return null;
    }
  }

  Future<void> writeHistoryCache(
    String userKey,
    List<ConversationSummary> items,
  ) => _storage.write(
    key: '$_historyCachePrefix$userKey',
    value: jsonEncode([for (final item in items) item.toJson()]),
  );

  Future<void> clearHistoryCache(String userKey) =>
      _storage.delete(key: '$_historyCachePrefix$userKey');

  Future<StoredConversation> getConversation(String id) async {
    final response = await _withTimeout(
      _client.get(
        _uri('/conversations/${Uri.encodeComponent(id)}'),
        headers: _headers(),
      ),
    );
    final json = await _readJson(response, 'Gagal membuka percakapan.');
    return StoredConversation.fromJson(json as Map<String, dynamic>);
  }

  Future<void> saveConversation(
    String id,
    String title,
    List<ChatMessage> messages,
  ) async {
    final response = await _withTimeout(
      _client.put(
        _uri('/conversations/${Uri.encodeComponent(id)}'),
        headers: _headers(json: true),
        body: jsonEncode({
          'id': id,
          'title': title,
          'messages': messages.map((message) => message.toJson()).toList(),
        }),
      ),
    );
    await _readJson(response, 'Riwayat belum tersimpan.');
  }

  Future<void> deleteConversation(String id) async {
    final response = await _withTimeout(
      _client.delete(
        _uri('/conversations/${Uri.encodeComponent(id)}'),
        headers: _headers(),
      ),
    );
    await _readJson(response, 'Gagal menghapus percakapan.');
  }

  Future<void> submitFeedback({required String rating}) async {
    final response = await _withTimeout(
      _client.post(
        _uri('/feedback'),
        headers: _headers(json: true),
        body: jsonEncode({'rating': rating}),
      ),
    );
    await _readJson(response, 'Penilaian belum tersimpan.');
  }

  Future<void> streamChat({
    required String question,
    required String? previousQuestion,
    required List<HistoryTurn> history,
    String? conversationId,
    Future<void>? abortTrigger,
    void Function()? onOpen,
    required void Function(String) onDelta,
    required void Function(bool?, String) onDone,
    required void Function(String) onError,
    void Function(Map<String, dynamic> meta)? onMeta,
  }) async {
    final request =
        http.AbortableRequest(
            'POST',
            _uri('/chat/stream'),
            abortTrigger: abortTrigger,
          )
          ..headers.addAll(_headers(json: true))
          ..body = jsonEncode({
            'question': question,
            'previous_question': previousQuestion,
            'history': history.map((turn) => turn.toJson()).toList(),
            'conversation_id': conversationId,
            'stream_mode': 'live',
          });
    final response = await _withTimeout(_client.send(request));
    await _captureGuestCookie(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = await response.stream.bytesToString();
      dynamic payload;
      try {
        payload = jsonDecode(body);
      } on FormatException {
        payload = null;
      }
      final detail = payload is Map ? payload['detail'] : null;
      throw MeurahApiException(
        detail is String && detail.isNotEmpty
            ? detail
            : 'Pertanyaan tidak terkirim (HTTP ${response.statusCode}).',
      );
    }

    // Respons diterima: percakapan akun sudah tercatat di server.
    onOpen?.call();

    var buffer = '';
    await for (final chunk
        in response.stream
            .transform(utf8.decoder)
            .timeout(
              _streamIdleTimeout,
              onTimeout: (sink) {
                sink.addError(
                  const MeurahApiException(
                    'Jawaban terhenti terlalu lama. Periksa koneksi lalu coba lagi.',
                  ),
                );
                sink.close();
              },
            )) {
      buffer += chunk;
      while (true) {
        final separator = RegExp(r'\r?\n\r?\n').firstMatch(buffer);
        if (separator == null) break;
        final event = buffer.substring(0, separator.start);
        buffer = buffer.substring(separator.end);
        _dispatchEvent(
          event,
          onDelta: onDelta,
          onDone: onDone,
          onError: onError,
          onMeta: onMeta,
        );
      }
    }
    if (buffer.trim().isNotEmpty) {
      _dispatchEvent(
        buffer,
        onDelta: onDelta,
        onDone: onDone,
        onError: onError,
        onMeta: onMeta,
      );
    }
  }

  void _dispatchEvent(
    String raw, {
    required void Function(String) onDelta,
    required void Function(bool?, String) onDone,
    required void Function(String) onError,
    void Function(Map<String, dynamic> meta)? onMeta,
  }) {
    var event = 'message';
    final data = <String>[];
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      if (line.startsWith('event:')) {
        event = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        data.add(line.substring(5).trimLeft());
      }
    }
    if (data.isEmpty) return;
    // Koneksi tidak stabil bisa memotong JSON di tengah; stream tidak boleh
    // ikut mati hanya karena satu event rusak.
    final Object? decoded;
    try {
      decoded = jsonDecode(data.join('\n'));
    } on FormatException {
      return;
    }
    if (decoded is! Map<String, dynamic>) return;
    final payload = decoded;
    switch (event) {
      case 'meta':
        onMeta?.call(payload);
        break;
      case 'delta':
        final text = payload['text'];
        if (text is String) onDelta(text);
        break;
      case 'done':
        onDone(payload['grounded'] as bool?, payload['message_id'] as String);
        break;
      case 'error':
        onError(payload['message'] as String);
        break;
    }
  }
}

class MeurahApiException implements Exception {
  const MeurahApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.required,
    required this.message,
    required this.downloadUrl,
    this.latestVersion,
    this.apkUrl,
    this.apkSha256,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) => AppUpdateInfo(
    required: json['required'] == true,
    message: json['message'] as String? ?? 'Versi baru tersedia.',
    downloadUrl: json['download_url'] as String? ?? '',
    latestVersion: json['latest_version'] as String?,
    apkUrl: json['apk_url'] as String?,
    apkSha256: json['sha256'] as String?,
  );

  final bool required;
  final String message;
  final String downloadUrl;
  final String? latestVersion;
  final String? apkUrl;
  final String? apkSha256;
}

class AuthConfig {
  const AuthConfig({required this.enabled, this.googleClientId});

  factory AuthConfig.fromJson(Map<String, dynamic> json) => AuthConfig(
    enabled: json['enabled'] == true,
    googleClientId: json['google_client_id'] as String?,
  );

  final bool enabled;
  final String? googleClientId;
}

class MeurahUser {
  const MeurahUser({required this.email, this.name, this.picture});

  factory MeurahUser.fromJson(Map<String, dynamic> json) => MeurahUser(
    email: json['email'] as String,
    name: json['name'] as String?,
    picture: json['picture'] as String?,
  );

  final String email;
  final String? name;
  final String? picture;
}

class HistoryTurn {
  const HistoryTurn(this.question, this.answer);
  final String question;
  final String answer;

  Map<String, String> toJson() => {'question': question, 'answer': answer};
}

class ChatMessage {
  ChatMessage({
    required this.role,
    required this.content,
    this.grounded,
    this.messageId,
    this.streaming = false,
    this.searching = false,
    this.error,
    this.feedback,
    this.stopped = false,
  });

  final String role;
  String content;
  bool? grounded;
  String? messageId;
  bool streaming;
  bool searching;
  String? error;
  String? feedback;
  bool stopped;

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    role: json['role'] as String,
    content: json['content'] as String,
    grounded: json['grounded'] as bool?,
    messageId: json['message_id'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'role': role,
    'content': content,
    'grounded': grounded,
    'message_id': messageId,
  };
}

class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messageCount,
  });

  factory ConversationSummary.fromJson(Map<String, dynamic> json) =>
      ConversationSummary(
        id: json['id'] as String,
        title: json['title'] as String,
        updatedAt: (json['updated_at'] as num).toDouble(),
        messageCount: json['n_messages'] as int,
      );

  final String id;
  final String title;
  final double updatedAt;
  final int messageCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'updated_at': updatedAt,
    'n_messages': messageCount,
  };
}

class StoredConversation {
  const StoredConversation({
    required this.id,
    required this.title,
    required this.messages,
  });

  factory StoredConversation.fromJson(Map<String, dynamic> json) =>
      StoredConversation(
        id: json['id'] as String,
        title: json['title'] as String,
        messages: (json['messages'] as List)
            .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final String title;
  final List<ChatMessage> messages;
}
