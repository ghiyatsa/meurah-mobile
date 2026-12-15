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

  /// Pemeriksaan terakhir gagal (jaringan/server), untuk membedakan
  /// "sudah terbaru" dari "belum bisa memeriksa" pada pemeriksaan manual.
  bool checkFailed = false;

  /// Diisi halaman untuk menawarkan pembaruan sekali per peluncuran.
  Future<void> Function(AppUpdateInfo info)? onAvailable;

  /// Diisi halaman untuk menawarkan pembaruan dari pemeriksaan manual
  /// (tombol di Pengaturan), melewati guard sekali per peluncuran.
  Future<void> Function(AppUpdateInfo info)? onManualAvailable;

  /// Periksa pembaruan. [manual] untuk ketukan pengguna di Pengaturan.
  /// Mengembalikan info terbaru, atau null bila sudah terbaru/gagal
  /// (lihat [checkFailed] untuk membedakannya).
  Future<AppUpdateInfo?> check({bool manual = false}) async {
    if (checking) return info;
    checking = true;
    checkFailed = false;
    try {
      final abi = await InAppUpdater.getPrimaryAbi();
      final result = await _api.fetchAppUpdateInfo(
        kCurrentAppVersion,
        abi: abi,
      );
      info = result;
      if (result != null) {
        if (manual) {
          await onManualAvailable?.call(result);
        } else {
          await onAvailable?.call(result);
        }
      }
      return result;
    } catch (_) {
      // Gagal memeriksa bukan alasan mengganggu; kartu pembaruan tetap
      // muncul di sidebar saat pemeriksaan berikutnya berhasil.
      info = null;
      checkFailed = true;
      return null;
    } finally {
      checking = false;
      notifyListeners();
    }
  }
}
