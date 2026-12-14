import 'package:flutter/foundation.dart';

import '../../meurah_api.dart';
import '../chat/chat_controller.dart';

/// Daftar riwayat percakapan akun beserta status pemuatannya.
///
/// Daftar disimpan di cache lokal per akun: saat aplikasi dibuka, cache
/// tampil seketika dan hanya percakapan terbaru yang diambil dari server.
class HistoryController extends ChangeNotifier {
  HistoryController(this._api, this._chat);

  final MeurahApi _api;
  final ChatController _chat;

  /// Jumlah percakapan terbaru yang diambil saat aplikasi dibuka.
  static const recentLimit = 5;

  List<ConversationSummary> conversations = [];
  bool loading = false;

  /// Akun pemilik cache; kosong berarti belum dipulihkan.
  String? _userKey;

  /// Diisi halaman; hanya akun yang punya riwayat.
  bool Function() signedIn = () => false;

  /// Dipanggil saat pemuatan diam-diam gagal butuh pesan ke pengguna.
  void Function(String message)? onError;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Pasang akun aktif dan tampilkan cache-nya (tanpa jaringan).
  Future<void> attachUser(String email) async {
    _userKey = email;
    final cached = await _api.readHistoryCache(email);
    if (cached != null && !_disposed) {
      conversations = cached;
      _notify();
    }
  }

  /// Lepas akun aktif beserta daftarnya.
  void detachUser() {
    _userKey = null;
    clear();
  }

  /// Muat daftar; tanpa [full] hanya percakapan terbaru (cukup untuk dibuka).
  Future<void> refresh({bool silent = false, bool full = false}) async {
    if (!signedIn()) return;
    // Tanpa cache, kerangka riwayat tetap tampil walau penyegaran diam-diam.
    if (!silent || conversations.isEmpty) {
      loading = true;
      _notify();
    }
    try {
      conversations = await _api.listConversations(
        limit: full ? null : recentLimit,
      );
      final key = _userKey;
      if (key != null) await _api.writeHistoryCache(key, conversations);
    } catch (error) {
      if (!silent) onError?.call(error.toString());
    } finally {
      loading = false;
      _notify();
    }
  }

  /// Buang daftar lokal, mis. setelah keluar dari akun.
  void clear() {
    conversations = [];
    loading = false;
    _notify();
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
      final key = _userKey;
      if (key != null) await _api.writeHistoryCache(key, conversations);
      _notify();
      return true;
    } catch (error) {
      onError?.call(error.toString());
      return false;
    }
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
