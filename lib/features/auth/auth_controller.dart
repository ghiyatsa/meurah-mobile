import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../meurah_api.dart';

/// Sesi akun: konfigurasi login, pengguna tersimpan, dan proses masuk/keluar.
class AuthController extends ChangeNotifier {
  AuthController(this._api);

  final MeurahApi _api;

  AuthConfig? config;
  MeurahUser? user;
  bool _googleInitialized = false;

  bool get googleAvailable => config?.enabled == true;

  Future<void> restore() async {
    user = await _api.restoreSession();
    notifyListeners();
  }

  Future<void> loadConfig() async {
    config = await _api.fetchAuthConfig();
    notifyListeners();
  }

  /// Masuk lewat Google. Null bila berhasil, selain itu pesan kesalahannya;
  /// string kosong berarti pengguna membatalkan.
  Future<String?> signIn() async {
    final current = config;
    if (current?.enabled != true) {
      return 'Login Google belum diaktifkan pada layanan ini.';
    }
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize(
          serverClientId: current!.googleClientId,
        );
        _googleInitialized = true;
      }
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const MeurahApiException(
          'Login Google tidak didukung pada perangkat ini.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate();
      final credential = account.authentication.idToken;
      if (credential == null) {
        throw const MeurahApiException('Google tidak mengirim token masuk.');
      }
      user = await _api.loginWithGoogle(credential);
      notifyListeners();
      return null;
    } catch (error) {
      if (error is GoogleSignInException) {
        if (error.code == GoogleSignInExceptionCode.canceled) return '';
        return error.description ??
            'Masuk dengan Google gagal (${error.code.name}).';
      }
      final message = error.toString();
      if (message.toLowerCase().contains('canceled')) return '';
      return message;
    }
  }

  /// Keluar dari akun di server dan Google.
  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } on Object {
      // Google Sign-Out gagal: tetap hapus session lokal
    } finally {
      await _api.logout();
      user = null;
      notifyListeners();
    }
  }
}
