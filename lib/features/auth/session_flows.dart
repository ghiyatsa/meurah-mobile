import 'dart:async';

import 'package:flutter/material.dart';

import '../../meurah_api.dart';
import '../auth/auth_controller.dart';
import '../auth/widgets/login_sheet.dart';
import '../auth/widgets/sign_out_sheet.dart';
import '../chat/chat_controller.dart';
import '../history/history_controller.dart';
import '../update/open_update_link.dart';
import '../update/update_controller.dart';
import '../update/widgets/update_prompt.dart';

/// Alur sesi yang butuh pohon widget: muat awal, tawaran masuk/pembaruan
/// sekali per peluncuran, lembar masuk dan keluar.
mixin SessionFlows<T extends StatefulWidget> on State<T> {
  AuthController get auth;
  UpdateController get update;
  HistoryController get history;
  ChatController get chat;
  GlobalKey<ScaffoldState> get scaffold;

  void showMessage(String message);
  void resetConversation();
  void setConnectionIssue(String? issue);

  bool _loginPrompted = false;
  bool _updatePrompted = false;
  Future<void>? _loginGate;

  bool get signedIn => auth.user != null;

  Future<void> bootstrap() async {
    // Cache dipakai lebih dulu di dalam loadConfig/restore: kegagalan
    // jaringan tidak lagi menjatuhkan aplikasi ke keadaan tamu bila sesi
    // dan konfigurasi terakhir tersimpan. Kegagalan tetap dilaporkan
    // lewat setConnectionIssue agar auto-reconnect terjadwal.
    Object? failure;
    final configFuture = auth.loadConfig();
    final userFuture = auth.restore();
    try {
      await configFuture;
    } catch (error) {
      failure ??= error;
    }
    try {
      await userFuture;
    } catch (error) {
      failure ??= error;
    }
    if (!mounted) return;
    setConnectionIssue(failure == null ? null : friendlyErrorMessage(failure));
    if (signedIn) {
      // Cache dibaca lebih dulu: daftar langsung tampil dan kunci akun
      // sudah terpasang sebelum penyegaran menyimpan hasilnya.
      await history.attachUser(auth.user!.email);
      if (!mounted) return;
      final lastId = await auth.rememberedConversationId();
      if (lastId != null && mounted) {
        ConversationSummary? found;
        for (final c in history.conversations) {
          if (c.id == lastId) {
            found = c;
            break;
          }
        }
        final summary =
            found ??
            ConversationSummary(
              id: lastId,
              title: '',
              updatedAt: 0,
              messageCount: 0,
            );
        unawaited(chat.open(summary));
      }
      unawaited(history.refresh(silent: true));
    } else if (failure == null) {
      _loginGate = _promptLoginOnce();
    }
    unawaited(update.check());
  }

  Future<void> _promptLoginOnce() async {
    if (_loginPrompted || !auth.googleAvailable) return;
    _loginPrompted = true;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await openLoginSheet();
  }

  Future<void> _promptUpdate(AppUpdateInfo info) async {
    if (_updatePrompted) return;
    _updatePrompted = true;
    await _loginGate;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _showUpdatePromptNow(info);
  }

  /// Tawaran manual dari Pengaturan: selalu tampilkan, lewati guard
  /// sekali per peluncuran (pengguna mungkin sudah men-skip popup awal).
  Future<void> promptUpdateNow(AppUpdateInfo info) async {
    _updatePrompted = true;
    if (!mounted) return;
    await _showUpdatePromptNow(info);
  }

  Future<void> _showUpdatePromptNow(AppUpdateInfo info) async {
    await showUpdatePrompt(
      context,
      info,
      onFallbackBrowser: (url) async {
        final issue = await openUpdateLink(url);
        if (issue != null) showMessage(issue);
      },
    );
  }

  /// Pasang callback pembaruan; panggil sekali saat init.
  void bindUpdatePrompt() {
    update.onAvailable = _promptUpdate;
    update.onManualAvailable = promptUpdateNow;
  }

  Future<bool> openLoginSheet() async {
    if (!auth.googleAvailable) {
      showMessage('Login Google belum diaktifkan pada layanan ini.');
      return false;
    }
    final ok = await showLoginSheet(context, signIn: auth.signIn);
    if (!ok || !mounted) return false;
    setConnectionIssue(null);
    scaffold.currentState?.closeDrawer();
    resetConversation();
    showMessage('Masuk sebagai ${auth.user?.email}.');
    await history.attachUser(auth.user!.email);
    if (!mounted) return true;
    unawaited(history.refresh(silent: true));
    return true;
  }

  Future<void> openSignOutSheet() async {
    final user = auth.user;
    if (user == null) return;
    final ok = await showSignOutSheet(
      context,
      user: user,
      signOut: auth.signOut,
    );
    if (!ok || !mounted) return;
    history.detachUser();
    scaffold.currentState?.closeDrawer();
    resetConversation();
    showMessage('Anda sudah keluar.');
  }

  void handleUpdateTap(String url) {
    final info = update.info;
    if (info != null) {
      unawaited(
        showUpdatePrompt(
          context,
          info,
          onFallbackBrowser: (fallbackUrl) async {
            final issue = await openUpdateLink(fallbackUrl);
            if (issue != null) showMessage(issue);
          },
        ),
      );
      return;
    }
    unawaited(() async {
      final issue = await openUpdateLink(url);
      if (issue != null) showMessage(issue);
    }());
  }
}
