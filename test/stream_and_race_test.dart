import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meurah_mobile/features/chat/chat_controller.dart';
import 'package:meurah_mobile/meurah_api.dart';

/// Satu event SSE: baris `event:` lalu satu baris `data:`.
String _event(String name, String data) => 'event: $name\ndata: $data\n\n';

void main() {
  group('cookie sesi', () {
    test('beberapa Set-Cookie dipisah tanpa terpotong atribut Expires', () {
      const header =
          'meurah_guest=abc123; Path=/; Expires=Wed, 01 Jan 2031 00:00:00 GMT, '
          'meurah_session=xyz789; Path=/; HttpOnly';

      expect(MeurahApi.cookieNamed(header, 'meurah_guest'), 'meurah_guest=abc123');
      expect(
        MeurahApi.cookieNamed(header, 'meurah_session'),
        'meurah_session=xyz789',
      );
      expect(MeurahApi.cookieNamed(header, 'lain'), isNull);
      expect(MeurahApi.cookieNamed(null, 'meurah_session'), isNull);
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

    test('hasil buka yang sudah dibatalkan tidak menimpa percakapan baru', () async {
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
    });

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
  });
}
