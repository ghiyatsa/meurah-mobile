import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meurah_mobile/features/chat/chat_controller.dart';
import 'package:meurah_mobile/features/history/history_controller.dart';
import 'package:meurah_mobile/meurah_api.dart';

ConversationSummary _item(String id, {String title = ''}) =>
    ConversationSummary(
      id: id,
      title: title.isEmpty ? 'Percakapan $id' : title,
      updatedAt: 1700000000,
      messageCount: 2,
    );

class _FakeMeurahApi extends MeurahApi {
  Future<List<ConversationSummary>?> Function(String userKey)? onReadCache;
  Future<List<ConversationSummary>> Function(int? limit)? onListConversations;
  Future<void> Function(String id)? onDeleteConversation;
  final List<List<ConversationSummary>> writtenCaches = [];

  @override
  Future<List<ConversationSummary>?> readHistoryCache(String userKey) =>
      onReadCache != null ? onReadCache!(userKey) : Future.value(null);

  @override
  Future<void> writeHistoryCache(
    String userKey,
    List<ConversationSummary> items,
  ) async {
    writtenCaches.add(List.of(items));
  }

  @override
  Future<List<ConversationSummary>> listConversations({int? limit}) =>
      onListConversations != null
      ? onListConversations!(limit)
      : Future.value(const []);

  @override
  Future<void> deleteConversation(String id) =>
      onDeleteConversation != null ? onDeleteConversation!(id) : Future.value();
}

void main() {
  group('HistoryController caching & race conditions', () {
    test('cache lambat tidak menimpa hasil refresh server yang lebih baru',
        () async {
      final api = _FakeMeurahApi();
      final chat = ChatController(api);
      final history = HistoryController(api, chat)..signedIn = () => true;

      final cacheCompleter = Completer<List<ConversationSummary>?>();
      api.onReadCache = (_) => cacheCompleter.future;
      api.onListConversations = (_) async => [_item('baru-1'), _item('baru-2')];

      final attachFuture = history.attachUser('mhs@unimal.ac.id');
      await history.refresh(silent: true);
      expect(history.conversations.map((c) => c.id), ['baru-1', 'baru-2']);

      // Cache lama baru selesai dibaca belakangan: tidak boleh menimpa server.
      cacheCompleter.complete([_item('lama-1')]);
      await attachFuture;

      expect(history.conversations.map((c) => c.id), ['baru-1', 'baru-2']);
      chat.dispose();
      history.dispose();
      api.dispose();
    });

    test('refresh lama yang selesai belakangan tidak menimpa refresh terbaru',
        () async {
      final api = _FakeMeurahApi();
      final chat = ChatController(api);
      final history = HistoryController(api, chat)..signedIn = () => true;

      final firstRefresh = Completer<List<ConversationSummary>>();
      final secondRefresh = Completer<List<ConversationSummary>>();
      var callCount = 0;
      api.onListConversations = (_) {
        callCount++;
        return callCount == 1 ? firstRefresh.future : secondRefresh.future;
      };

      final f1 = history.refresh(silent: true);
      final f2 = history.refresh(silent: true);

      secondRefresh.complete([_item('terbaru')]);
      await f2;
      expect(history.conversations.map((c) => c.id), ['terbaru']);

      firstRefresh.complete([_item('basi')]);
      await f1;
      expect(history.conversations.map((c) => c.id), ['terbaru']);

      chat.dispose();
      history.dispose();
      api.dispose();
    });

    test('gagal hapus di server tidak menghapus percakapan dari daftar & cache',
        () async {
      final api = _FakeMeurahApi();
      final chat = ChatController(api);
      final history = HistoryController(api, chat)..signedIn = () => true;

      api.onListConversations = (_) async => [_item('c1'), _item('c2')];
      await history.refresh();

      api.onDeleteConversation = (_) async {
        throw const MeurahApiException('Gagal menghapus');
      };

      String? errorMessage;
      history.onError = (msg) => errorMessage = msg;

      final deleted = await history.delete(_item('c1'));
      expect(deleted, isFalse);
      expect(errorMessage, 'Gagal menghapus');
      expect(history.conversations.map((c) => c.id), ['c1', 'c2']);

      chat.dispose();
      history.dispose();
      api.dispose();
    });
  });
}
