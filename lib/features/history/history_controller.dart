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

  /// Riwayat lengkap sudah pernah dimuat pada sesi ini. Selama masih hanya
  /// [recentLimit] terbaru, panel menawarkan "Muat semua riwayat".
  bool loadedFull = false;

  /// Akun pemilik cache; kosong berarti belum dipulihkan.
  String? _userKey;

  /// Token akun & token permintaan untuk mencegah race condition antara
  /// baca cache lokal, beberapa refresh bersamaan, dan keluar akun.
  int _userToken = 0;
  int _refreshToken = 0;
  bool _loadedFromServer = false;
  bool _fullRequested = false;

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
    final userToken = ++_userToken;
    _refreshToken++;
    _userKey = email;
    _loadedFromServer = false;
    _fullRequested = false;
    loadedFull = false;
    final cached = await _api.readHistoryCache(email);
    if (_disposed || userToken != _userToken || _loadedFromServer) return;
    // Percakapan lokal-only (gagal tersimpan ke server) ikut ditampilkan
    // agar tetap bisa dibuka kembali dari sidebar.
    final merged = await _withLocalOnly(cached ?? const []);
    if (_disposed || userToken != _userToken || _loadedFromServer) return;
    if (merged.isNotEmpty) {
      conversations = merged;
      // Cache berisi lebih dari lima percakapan berarti dulu pernah dimuat
      // lengkap; tombol "muat semua" tidak perlu muncul lagi.
      loadedFull = (cached?.length ?? 0) > recentLimit;
      _notify();
    }
  }

  /// Gabungkan daftar dasar dengan percakapan yang hanya ada di cache
  /// lokal (belum tersimpan ke server), urut terbaru lebih dulu.
  Future<List<ConversationSummary>> _withLocalOnly(
    List<ConversationSummary> base,
  ) async {
    final key = _userKey;
    if (key == null) return base;
    final locals = await _api.localConversationSummaries(key);
    if (locals.isEmpty) return base;
    final ids = base.map((c) => c.id).toSet();
    final merged = [
      ...base,
      for (final local in locals)
        if (!ids.contains(local.id)) local,
    ];
    merged.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return merged;
  }

  /// Lepas akun aktif beserta daftarnya.
  void detachUser() {
    _userToken++;
    _refreshToken++;
    _userKey = null;
    _loadedFromServer = false;
    _fullRequested = false;
    clear();
  }

  /// Muat daftar; tanpa [full] hanya percakapan terbaru (cukup untuk dibuka).
  Future<void> refresh({bool silent = false, bool full = false}) async {
    if (!signedIn()) return;
    final userToken = _userToken;
    final refreshToken = ++_refreshToken;
    if (full) _fullRequested = true;
    final wantFull = full || loadedFull || _fullRequested;

    // Tanpa cache, kerangka riwayat tetap tampil walau penyegaran diam-diam.
    if (!silent || conversations.isEmpty) {
      loading = true;
      _notify();
    }
    try {
      // Setelah pengguna memuat semua riwayat, penyegaran berikutnya tetap
      // memuat semuanya — jangan menyusut kembali ke lima terbaru.
      final fresh = await _api.listConversations(
        limit: wantFull ? null : recentLimit,
      );
      if (_disposed ||
          userToken != _userToken ||
          refreshToken != _refreshToken) {
        return;
      }
      // Daftar tampil menggabungkan percakapan lokal-only; cache yang
      // disimpan tetap daftar server apa adanya.
      final merged = await _withLocalOnly(fresh);
      if (_disposed ||
          userToken != _userToken ||
          refreshToken != _refreshToken) {
        return;
      }
      conversations = merged;
      _loadedFromServer = true;
      if (wantFull) loadedFull = true;
      final key = _userKey;
      if (key != null) await _api.writeHistoryCache(key, fresh);
    } catch (error) {
      if (!_disposed &&
          userToken == _userToken &&
          refreshToken == _refreshToken &&
          !silent) {
        onError?.call(friendlyErrorMessage(error));
      }
    } finally {
      if (!_disposed &&
          userToken == _userToken &&
          refreshToken == _refreshToken) {
        loading = false;
        _notify();
      }
    }
  }

  /// Buang daftar lokal, mis. setelah keluar dari akun.
  void clear() {
    conversations = [];
    loading = false;
    loadedFull = false;
    _notify();
  }

  Future<void> open(ConversationSummary summary) async {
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
      onError?.call(friendlyErrorMessage(error));
      return false;
    }
  }
}

/// Label kelompok riwayat: hari ini, kemarin, sepekan, sebulan, lalu lama.
String groupLabel(double timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch((timestamp * 1000).round());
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
