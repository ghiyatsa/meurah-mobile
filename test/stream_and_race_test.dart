import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meurah_mobile/features/chat/chat_controller.dart';
import 'package:meurah_mobile/features/history/history_controller.dart';
import 'package:meurah_mobile/meurah_api.dart';

/// Satu event SSE: baris `event:` lalu satu baris `data:`.
String _event(String name, String data) => 'event: $name\ndata: $data\n\n';

void main() {
  group('cookie sesi', () {
    test('beberapa Set-Cookie dipisah tanpa terpotong atribut Expires', () {
      const header =
          'meurah_guest=abc123; Path=/; Expires=Wed, 01 Jan 2031 00:00:00 GMT, '
          'meurah_session=xyz789; Path=/; HttpOnly';

      expect(
        MeurahApi.cookieNamed(header, 'meurah_guest'),
        'meurah_guest=abc123',
      );
      expect(
        MeurahApi.cookieNamed(header, 'meurah_session'),
        'meurah_session=xyz789',
      );
      expect(MeurahApi.cookieNamed(header, 'lain'), isNull);
      expect(MeurahApi.cookieNamed(null, 'meurah_session'), isNull);
    });
  });

  group('pesan error ramah', () {
    test('detail teknis digenerikkan, tidak bocor ke UI', () {
      const generic = 'Terjadi kesalahan. Coba lagi.';
      for (final raw in [
        'HttpException: Connection closed before full header was received, uri = https://x.id/chat',
        'HandshakeException: Connection terminated during handshake',
        'ClientException with SocketException: Connection refused, uri = https://x.id',
        'FormatException: Unexpected character (at character 12)',
        "type 'Null' is not a subtype of type 'String' in type cast",
        'Request failed with status code 400 from https://x.id/chat payload',
        'SomethingUnexpectedHappenedWithoutIndonesianWords',
      ]) {
        final mapped = friendlyErrorMessage(raw);
        expect(mapped, isNot(raw), reason: raw);
        expect(mapped.toLowerCase(), contains('coba lagi'), reason: raw);
        expect(mapped.toLowerCase(), isNot(contains('exception')), reason: raw);
        expect(mapped, isNot(contains('http')), reason: raw);
        // Hasil pemetaan bersifat idempoten.
        expect(friendlyErrorMessage(mapped), mapped);
      }
      expect(generic, friendlyErrorMessage(''));
    });

    test('kategori jaringan dan server dipetakan ramah', () {
      expect(
        friendlyErrorMessage('SocketException: Failed host lookup: x.id'),
        contains('Tidak ada koneksi'),
      );
      expect(
        friendlyErrorMessage('TimeoutException after 0:00:30.000000'),
        contains('Tidak ada koneksi'),
      );
      expect(
        friendlyErrorMessage('DioException: 503 Service Unavailable'),
        contains('sedang bermasalah'),
      );
      expect(
        friendlyErrorMessage('429 Too Many Requests'),
        contains('Terlalu banyak'),
      );
    });

    test('pesan ramah yang sudah ada diteruskan apa adanya', () {
      for (final friendly in [
        'Arsip akademik sedang bermasalah. Coba lagi sebentar lagi.',
        'Jawaban terputus karena gangguan teknis. Coba lagi.',
        'Kuota penggunaan hari ini sudah habis. Coba lagi besok.',
        'Tidak ada koneksi. Periksa internet lalu coba lagi.',
        'Terjadi kesalahan. Coba lagi.',
        'Sesi Anda telah berakhir. Masuk kembali untuk melanjutkan.',
        'Jawaban disalin.',
        'Percakapan dihapus.',
        'Anda sudah keluar.',
        'Tautan tidak dapat dibuka.',
      ]) {
        expect(friendlyErrorMessage(friendly), friendly, reason: friendly);
      }
      // Pesan terkendali dari lapisan API juga diteruskan.
      expect(
        friendlyErrorMessage(
          const MeurahApiException('Percakapan tidak ditemukan.'),
        ),
        'Percakapan tidak ditemukan.',
      );
    });
  });

  group('stream jawaban', () {
    test('event meta, delta, dan done diteruskan berurutan', () async {
      final body = [
        _event('meta', '{"message_id":"m1","searching":true}'),
        _event('delta', '{"text":"Halo"}'),
        _event('delta', '{"text":" dunia"}'),
        _event('done', '{"grounded":true,"message_id":"m1"}'),
      ].join();
      final api = MeurahApi(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      addTearDown(api.dispose);

      final deltas = <String>[];
      Map<String, dynamic>? meta;
      bool? grounded;
      String? doneId;

      await api.streamChat(
        question: 'halo',
        previousQuestion: null,
        history: const [],
        onMeta: (value) => meta = value,
        onDelta: deltas.add,
        onDone: (value, id) {
          grounded = value;
          doneId = id;
        },
        onError: fail,
      );

      expect(meta?['message_id'], 'm1');
      expect(deltas, ['Halo', ' dunia']);
      expect(grounded, isTrue);
      expect(doneId, 'm1');
    });

    test('satu event JSON rusak tidak mematikan stream', () async {
      final body = [
        _event('delta', '{"text":"A"}'),
        _event('delta', '{rusak'),
        _event('delta', '{"text":"B"}'),
        _event('done', '{"grounded":false,"message_id":"m2"}'),
      ].join();
      final api = MeurahApi(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      addTearDown(api.dispose);

      final deltas = <String>[];
      var done = false;
      await api.streamChat(
        question: 'halo',
        previousQuestion: null,
        history: const [],
        onDelta: deltas.add,
        onDone: (_, id) => done = true,
        onError: fail,
      );

      expect(deltas, ['A', 'B']);
      expect(done, isTrue);
    });

    test('kegagalan total memasang banner global lintas percakapan', () async {
      final api = MeurahApi(
        client: MockClient((_) async {
          throw http.ClientException(
            'Failed host lookup: api.example.id',
            Uri.parse('https://api.example.id/chat'),
          );
        }),
      );
      addTearDown(api.dispose);
      final chat = ChatController(api);
      addTearDown(chat.dispose);

      await chat.ask('halo dunia');

      expect(chat.messages.last.error, contains('Tidak ada koneksi'));
      expect(chat.promptError, contains('Tidak ada koneksi'));
      final seq = chat.promptErrorSeq;
      expect(seq, greaterThan(0));

      // Pindah percakapan baru: banner global tidak ikut ter-reset.
      chat.reset();
      expect(chat.messages, isEmpty);
      expect(chat.promptError, contains('Tidak ada koneksi'));
      expect(chat.promptErrorSeq, seq);
    });

    test(
      'reconnect membersihkan banner jaringan, bukan galat server',
      () async {
        var calls = 0;
        final api = MeurahApi(
          client: MockClient((_) async {
            calls++;
            if (calls <= 3) {
              throw http.ClientException(
                'Failed host lookup: api.example.id',
                Uri.parse('https://api.example.id/chat'),
              );
            }
            return http.Response('{}', 200);
          }),
        );
        addTearDown(api.dispose);
        final chat = ChatController(api);
        addTearDown(chat.dispose);
        chat.signedIn = () => true;

        await chat.ask('halo dunia');
        expect(chat.promptError, contains('Tidak ada koneksi'));
        expect(chat.saveIssue, contains('Tidak ada koneksi'));

        chat.setOnline(true);
        expect(chat.promptError, isNull);
        // Penyimpanan percakapan dicoba ulang saat online; teks galat
        // simpan yang tertinggal ikut hilang bila berhasil.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(chat.saveIssue, isNull);

        chat.promptError =
            'Layanan sedang bermasalah. Coba lagi beberapa saat.';
        chat.setOnline(false);
        chat.setOnline(true);
        expect(chat.promptError, contains('Layanan sedang bermasalah'));
      },
    );

    test('galat jaringan sebelum delta dicoba sekali lagi', () async {
      var calls = 0;
      final body = [
        _event('delta', '{"text":"Halo"}'),
        _event('done', '{"grounded":true,"message_id":"m9"}'),
      ].join();
      final api = MeurahApi(
        client: MockClient((_) async {
          calls++;
          if (calls == 1) {
            throw http.ClientException(
              'Failed host lookup: api.example.id',
              Uri.parse('https://api.example.id/chat'),
            );
          }
          return http.Response(body, 200);
        }),
      );
      addTearDown(api.dispose);
      final chat = ChatController(api);
      addTearDown(chat.dispose);

      await chat.ask('halo dunia');

      expect(calls, 2);
      expect(chat.messages.last.content, 'Halo');
      expect(chat.messages.last.error, isNull);
      expect(chat.promptError, isNull);
    });

    test('gagal simpan masuk ke banner global yang sama', () async {
      final body = [
        _event('delta', '{"text":"Halo"}'),
        _event('done', '{"grounded":true,"message_id":"m10"}'),
      ].join();
      final api = MeurahApi(
        client: MockClient((request) async {
          if (request.method == 'PUT') {
            throw http.ClientException(
              'Failed host lookup: api.example.id',
              Uri.parse('https://api.example.id/conversations/x'),
            );
          }
          return http.Response(body, 200);
        }),
      );
      addTearDown(api.dispose);
      final chat = ChatController(api);
      addTearDown(chat.dispose);
      chat.signedIn = () => true;

      await chat.ask('halo dunia');

      // Jawaban berhasil, tetapi penyimpanannya gagal: pesannya tampil
      // di banner global yang sama, bukan teks terpisah di composer.
      expect(chat.messages.last.content, 'Halo');
      expect(chat.messages.last.error, isNull);
      expect(chat.saveIssue, contains('Tidak ada koneksi'));
      expect(chat.promptError, contains('Tidak ada koneksi'));
    });
  });

  group('balapan buka percakapan', () {
    ConversationSummary summary(String id) => ConversationSummary(
      id: id,
      title: 'Judul $id',
      updatedAt: 0,
      messageCount: 2,
    );

    String conversation(String id) =>
        '{"id":"$id","title":"Judul $id","messages":['
        '{"role":"user","content":"hai"},'
        '{"role":"assistant","content":"halo","grounded":true}]}';

    test(
      'hasil buka yang sudah dibatalkan tidak menimpa percakapan baru',
      () async {
        final pending = Completer<void>();
        final api = MeurahApi(
          client: MockClient((request) async {
            await pending.future;
            final id = request.url.pathSegments.last;
            return http.Response(conversation(id), 200);
          }),
        );
        addTearDown(api.dispose);
        final chat = ChatController(api);
        addTearDown(chat.dispose);

        final opening = chat.open(summary('a'));
        chat.reset();
        pending.complete();
        await opening;

        expect(chat.messages, isEmpty);
        expect(chat.conversationId, isNull);
        expect(chat.opening, isFalse);
      },
    );

    test('buka yang tidak dibatalkan mengisi pesan', () async {
      final api = MeurahApi(
        client: MockClient(
          (request) async =>
              http.Response(conversation(request.url.pathSegments.last), 200),
        ),
      );
      addTearDown(api.dispose);
      final chat = ChatController(api);
      addTearDown(chat.dispose);

      await chat.open(summary('b'));

      expect(chat.conversationId, 'b');
      expect(chat.messages, hasLength(2));
      expect(chat.messages.first.content, 'hai');
      expect(chat.opening, isFalse);
    });

    test(
      'penyegaran server mempertahankan pasangan prompt gagal dari cache',
      () async {
        final binding = TestWidgetsFlutterBinding.ensureInitialized();
        final tmp = await Directory.systemTemp.createTemp('meurah_open_test');
        const channel = MethodChannel('plugins.flutter.io/path_provider');
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (_) async => tmp.path,
        );
        addTearDown(() async {
          binding.defaultBinaryMessenger.setMockMethodCallHandler(
            channel,
            null,
          );
          try {
            // Penulisan cache dari open() berjalan tanpa await; beri
            // jeda lalu hapus best-effort (OS membersihkan sisanya).
            await Future<void>.delayed(const Duration(milliseconds: 100));
            if (await tmp.exists()) await tmp.delete(recursive: true);
          } on Object {
            // abaikan
          }
        });
        final api = MeurahApi(
          client: MockClient(
            (request) async =>
                http.Response(conversation(request.url.pathSegments.last), 200),
          ),
        );
        addTearDown(api.dispose);
        await api.writeConversationCache('user@test.id', 'c1', 'Judul c1', [
          ChatMessage(role: 'user', content: 'hai'),
          ChatMessage(role: 'assistant', content: 'halo', grounded: true),
          ChatMessage(role: 'user', content: 'hallo'),
          ChatMessage(
            role: 'assistant',
            content: '',
            error: 'Tidak ada koneksi. Periksa internet lalu coba lagi.',
          ),
        ]);
        final chat = ChatController(api);
        addTearDown(chat.dispose);
        chat.cacheUserKey = () => 'user@test.id';
        chat.online = false; // banner jaringan hanya disinkronkan saat offline

        await chat.open(summary('c1'));

        // Server hanya punya dua pesan pertama; pasangan gagal dari
        // cache dipertahankan di ujung agar tetap bisa di-retry.
        expect(chat.messages, hasLength(4));
        expect(chat.messages[2].content, 'hallo');
        expect(chat.messages.last.isUser, isFalse);
        expect(chat.messages.last.error, contains('Tidak ada koneksi'));
        expect(chat.messages.last.content, isEmpty);
        // Banner global ikut menyala dari pasangan gagal tersebut.
        expect(chat.promptError, contains('Tidak ada koneksi'));
      },
    );

    test('prompt sama di ujung server tetap berstatus gagal', () async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final tails = <String, String>{
        'userOnly': '{"role":"user","content":"hallo"}',
        'emptyAnswer':
            '{"role":"user","content":"hallo"},'
            '{"role":"assistant","content":""}',
      };
      for (final entry in tails.entries) {
        final tmp = await Directory.systemTemp.createTemp('meurah_tail_test');
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (_) async => tmp.path,
        );
        try {
          final body =
              '{"id":"c1","title":"Judul c1","messages":['
              '{"role":"user","content":"hai"},'
              '{"role":"assistant","content":"halo","grounded":true},'
              '${entry.value}]}';
          final api = MeurahApi(
            client: MockClient((_) async => http.Response(body, 200)),
          );
          await api.writeConversationCache('user@test.id', 'c1', 'Judul c1', [
            ChatMessage(role: 'user', content: 'hai'),
            ChatMessage(role: 'assistant', content: 'halo', grounded: true),
            ChatMessage(role: 'user', content: 'hallo'),
            ChatMessage(
              role: 'assistant',
              content: '',
              error: 'Tidak ada koneksi. Periksa internet lalu coba lagi.',
            ),
          ]);
          final chat = ChatController(api);
          chat.cacheUserKey = () => 'user@test.id';
          chat.online = false;

          await chat.open(summary('c1'));

          // Prompt dari server dipertahankan tanpa dobel, tetapi status
          // gagalnya dipasang kembali: jawaban error kosong di ujung.
          expect(
            chat.messages.where((m) => m.isUser && m.content == 'hallo'),
            hasLength(1),
            reason: entry.key,
          );
          expect(chat.messages.last.isUser, isFalse, reason: entry.key);
          expect(chat.messages.last.content, isEmpty, reason: entry.key);
          expect(
            chat.messages.last.error,
            contains('Tidak ada koneksi'),
            reason: entry.key,
          );
          expect(
            chat.promptError,
            contains('Tidak ada koneksi'),
            reason: entry.key,
          );
          chat.dispose();
          api.dispose();
        } finally {
          binding.defaultBinaryMessenger.setMockMethodCallHandler(
            channel,
            null,
          );
          try {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            if (await tmp.exists()) await tmp.delete(recursive: true);
          } on Object {
            // abaikan
          }
        }
      }
    });
  });

  group('riwayat lokal-only', () {
    test(
      'sidebar memuat percakapan yang belum ada di server dan bisa dihapus',
      () async {
        final binding = TestWidgetsFlutterBinding.ensureInitialized();
        final tmp = await Directory.systemTemp.createTemp('meurah_hist_test');
        const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
        const storageChannel = MethodChannel(
          'plugins.it_nomads.com/flutter_secure_storage',
        );
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          pathChannel,
          (_) async => tmp.path,
        );
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          storageChannel,
          (_) async => null,
        );
        addTearDown(() async {
          binding.defaultBinaryMessenger.setMockMethodCallHandler(
            pathChannel,
            null,
          );
          binding.defaultBinaryMessenger.setMockMethodCallHandler(
            storageChannel,
            null,
          );
          try {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            if (await tmp.exists()) await tmp.delete(recursive: true);
          } on Object {
            // abaikan
          }
        });
        final api = MeurahApi(
          client: MockClient((request) async {
            if (request.method == 'GET' &&
                request.url.pathSegments.last == 'conversations') {
              return http.Response(
                '{"conversations":[{"id":"s1","title":"Dari server",'
                '"updated_at":1,"n_messages":2}]}',
                200,
              );
            }
            if (request.method == 'DELETE') {
              return http.Response(
                '{"detail":"Percakapan tidak ditemukan."}',
                404,
              );
            }
            return http.Response('{}', 404);
          }),
        );
        addTearDown(api.dispose);
        ChatMessage failedUser() =>
            ChatMessage(role: 'user', content: 'Bagaimana pengisian KRS?');
        ChatMessage failedAnswer() => ChatMessage(
          role: 'assistant',
          content: '',
          error: 'Tidak ada koneksi. Periksa internet lalu coba lagi.',
        );
        await api.writeConversationCache('user@test.id', 'c1', 'Judul c1', [
          failedUser(),
          failedAnswer(),
        ]);
        final chat = ChatController(api);
        addTearDown(chat.dispose);
        chat.cacheUserKey = () => 'user@test.id';
        final history = HistoryController(api, chat);
        addTearDown(history.dispose);
        history.signedIn = () => true;

        await history.attachUser('user@test.id');
        expect(history.conversations.map((c) => c.id), contains('c1'));

        await history.refresh();
        final ids = history.conversations.map((c) => c.id).toList();
        expect(ids, containsAll(['c1', 's1']));
        expect(ids.first, 'c1');

        // Hapus lokal-only: 404 dari server ditoleransi, cache ikut hilang.
        chat.conversationId = 'c1';
        chat.messages.addAll([failedUser(), failedAnswer()]);
        await chat.delete(
          const ConversationSummary(
            id: 'c1',
            title: 'Judul c1',
            updatedAt: 0,
            messageCount: 2,
          ),
        );
        expect(chat.messages, isEmpty);
        expect(chat.conversationId, isNull);
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(await api.readConversationCache('user@test.id', 'c1'), isNull);
        expect(await api.localConversationSummaries('user@test.id'), isEmpty);
      },
    );
  });

  group('penilaian jawaban', () {
    test('ketuk sama menarik penilaian, ketuk lawan beralih', () async {
      final bodies = <String>[];
      final api = MeurahApi(
        client: MockClient((request) async {
          bodies.add(request.body);
          return http.Response('{"saved":true}', 200);
        }),
      );
      addTearDown(api.dispose);
      final chat = ChatController(api);
      addTearDown(chat.dispose);
      final message = ChatMessage(
        role: 'assistant',
        content: 'halo',
        messageId: 'm1',
      );

      await chat.rate(message, 'up');
      expect(message.feedback, 'up');
      await chat.rate(message, 'up');
      expect(message.feedback, isNull);
      await chat.rate(message, 'down');
      expect(message.feedback, 'down');

      expect(bodies, hasLength(3));
      expect(bodies[0], contains('"rating":"up"'));
      expect(bodies[1], contains('"rating":null'));
      expect(bodies[2], contains('"rating":"down"'));
      expect(bodies.every((b) => b.contains('"message_id":"m1"')), isTrue);
    });
  });
}
