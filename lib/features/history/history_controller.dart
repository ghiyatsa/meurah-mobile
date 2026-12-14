import 'package:flutter/foundation.dart';

import '../../meurah_api.dart';
import '../chat/chat_controller.dart';

/// Daftar riwayat percakapan akun beserta status pemuatannya.
class HistoryController extends ChangeNotifier {
  HistoryController(this._api, this._chat);

  final MeurahApi _api;
  final ChatController _chat;

  List<ConversationSummary> conversations = [];
  bool loading = false;

  /// Diisi halaman; hanya akun yang punya riwayat.
  bool Function() signedIn = () => false;

  /// Dipanggil saat pemuatan diam-diam gagal butuh pesan ke pengguna.
  void Function(String message)? onError;

  Future<void> refresh({bool silent = false}) async {
    if (!signedIn()) return;
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      conversations = await _api.listConversations();
    } catch (error) {
      if (!silent) onError?.call(error.toString());
    } finally {
      if (!silent) {
        loading = false;
        notifyListeners();
      } else {
        notifyListeners();
      }
    }
  }

  /// Buang daftar lokal, mis. setelah keluar dari akun.
  void clear() {
    conversations = [];
    loading = false;
    notifyListeners();
  }

  Future<void> open(ConversationSummary summary) async {
    if (loading) return;
    await _chat.open(summary);
  }

  /// Benar bila percakapan terhapus di server dan dari daftar lokal.
  Future<bool> delete(ConversationSummary summary) async {
    try {
      await _chat.delete(summary);
      conversations.removeWhere((item) => item.id == summary.id);
      notifyListeners();
      return true;
    } catch (error) {
      onError?.call(error.toString());
      return false;
    }
  }

  /// Kelompokkan riwayat menurut label waktu untuk panel samping.
  Map<String, List<ConversationSummary>> get grouped {
    final groups = <String, List<ConversationSummary>>{};
    for (final item in conversations) {
      groups.putIfAbsent(groupLabel(item.updatedAt), () => []).add(item);
    }
    return groups;
  }
}

/// Label kelompok riwayat: hari ini, kemarin, sepekan, sebulan, lalu lama.
String groupLabel(double timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch((timestamp * 1000).round());
  final today = DateTime.now();
  final days = DateTime(today.year, today.month, today.day)
      .difference(DateTime(date.year, date.month, date.day))
      .inDays;
  if (days <= 0) return 'Hari ini';
  if (days == 1) return 'Kemarin';
  if (days < 7) return '7 hari terakhir';
  if (days < 30) return '30 hari terakhir';
  return 'Lebih lama';
}
