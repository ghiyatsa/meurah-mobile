import 'package:flutter_test/flutter_test.dart';
import 'package:meurah_mobile/features/update/in_app_updater.dart';
import 'package:meurah_mobile/meurah_api.dart';

void main() {
  group('InAppUpdater', () {
    test('hanya menerima URL APK HTTPS dari host tepercaya', () {
      expect(
        InAppUpdater.isTrustedApkUrl(
          'https://huggingface.co/datasets/ghiyatsa/meurah-unduhan/resolve/main/meurah-1.3.4-android-arm64-v8a.apk',
        ),
        isTrue,
      );
      expect(
        InAppUpdater.isTrustedApkUrl(
          'https://meurah.ghiyatsa.web.id/meurah.apk',
        ),
        isTrue,
      );
      expect(
        InAppUpdater.isTrustedApkUrl('http://huggingface.co/meurah.apk'),
        isFalse,
      );
      expect(
        InAppUpdater.isTrustedApkUrl('https://evil.example.com/meurah.apk'),
        isFalse,
      );
      expect(InAppUpdater.isTrustedApkUrl(null), isFalse);
    });

    test('AppUpdateInfo mem-parsing apk_url dan sha256 opsional', () {
      final info = AppUpdateInfo.fromJson({
        'required': true,
        'latest_version': '1.3.5',
        'message': 'Pembaruan tersedia.',
        'download_url': 'https://meurah.ghiyatsa.web.id/unduh',
        'apk_url':
            'https://huggingface.co/datasets/ghiyatsa/meurah-unduhan/resolve/main/meurah-1.3.5-android-arm64-v8a.apk',
        'sha256': 'abc123',
      });

      expect(info.required, isTrue);
      expect(info.latestVersion, '1.3.5');
      expect(info.apkUrl, contains('meurah-1.3.5-android-arm64-v8a.apk'));
      expect(info.apkSha256, 'abc123');
    });
  });
}
