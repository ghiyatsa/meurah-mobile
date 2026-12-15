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

  /// Pulihkan sesi; bila jaringan gagal, pakai profil ter-cache agar
  /// aplikasi tetap masuk secara lokal (error tetap dilempar agar
  /// pemanggil menandai keadaan offline).
  Future<void> restore() async {
    try {
      user = await _api.restoreSession();
    } catch (e) {
      user ??= await _api.cachedUser();
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  Future<void> loadConfig() async {
    try {
      config = await _api.fetchAuthConfig();
    } catch (e) {
      config ??= await _api.cachedAuthConfig();
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  /// ID percakapan terakhir untuk dibuka kembali saat aplikasi dibuka.
  Future<String?> rememberedConversationId() => _api.lastConversationId();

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
        if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
            error.code ==
                GoogleSignInExceptionCode.providerConfigurationError) {
          return 'Masuk dengan Google belum dikonfigurasi dengan benar untuk aplikasi ini.';
        }
        if (error.code == GoogleSignInExceptionCode.interrupted) {
          return 'Masuk dengan Google terganggu. Coba lagi.';
        }
        return friendlyErrorMessage(error);
      }
      final message = error.toString();
      if (message.toLowerCase().contains('canceled')) return '';
      return friendlyErrorMessage(error);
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
