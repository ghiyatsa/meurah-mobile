import 'package:flutter/foundation.dart';

import '../../app/app_info.dart';
import '../../meurah_api.dart';
import 'in_app_updater.dart';

/// Pemeriksaan versi aplikasi terhadap rilis server.
class UpdateController extends ChangeNotifier {
  UpdateController(this._api);

  final MeurahApi _api;

  AppUpdateInfo? info;
  bool checking = false;

  /// Diisi halaman untuk menawarkan pembaruan sekali per peluncuran.
  Future<void> Function(AppUpdateInfo info)? onAvailable;

  Future<void> check() async {
    if (checking) return;
    checking = true;
    try {
      final abi = await InAppUpdater.getPrimaryAbi();
      final result = await _api.fetchAppUpdateInfo(
        kCurrentAppVersion,
        abi: abi,
      );
      info = result;
      notifyListeners();
      if (result != null) await onAvailable?.call(result);
    } catch (_) {
      // Gagal memeriksa bukan alasan mengganggu; kartu pembaruan tetap
      // muncul di sidebar saat pemeriksaan berikutnya berhasil.
      info = null;
      notifyListeners();
    } finally {
      checking = false;
    }
  }
}
