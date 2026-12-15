import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meurah_mobile/features/update/update_controller.dart';
import 'package:meurah_mobile/meurah_api.dart';

void main() {
  group('pemeriksaan pembaruan manual', () {
    test('tersedia: callback manual dipanggil, bukan callback awal', () async {
      final api = MeurahApi(
        client: MockClient(
          (_) async => http.Response(
            '{"update":{"required":false,'
            '"message":"Versi baru tersedia.",'
            '"download_url":"https://example.com/app.apk",'
            '"latest_version":"9.9.9",'
            '"apk_url":"https://example.com/app.apk",'
            '"apk_sha256":"abc"}}',
            200,
          ),
        ),
      );
      addTearDown(api.dispose);
      final controller = UpdateController(api);
      addTearDown(controller.dispose);
      var manualCalls = 0;
      var autoCalls = 0;
      controller.onManualAvailable = (_) async => manualCalls++;
      controller.onAvailable = (_) async => autoCalls++;

      final result = await controller.check(manual: true);

      expect(result?.latestVersion, '9.9.9');
      expect(manualCalls, 1);
      expect(autoCalls, 0);
      expect(controller.checkFailed, isFalse);
      expect(controller.checking, isFalse);
    });

    test('sudah terbaru: hasil null tanpa flag gagal', () async {
      final api = MeurahApi(
        client: MockClient((_) async => http.Response('{"update":null}', 200)),
      );
      addTearDown(api.dispose);
      final controller = UpdateController(api);
      addTearDown(controller.dispose);

      final result = await controller.check(manual: true);

      expect(result, isNull);
      expect(controller.checkFailed, isFalse);
      expect(controller.info, isNull);
    });

    test('gagal jaringan: hasil null dengan flag gagal', () async {
      final api = MeurahApi(
        client: MockClient((_) async {
          throw http.ClientException(
            'Failed host lookup: api.example.id',
            Uri.parse('https://api.example.id/app/update'),
          );
        }),
      );
      addTearDown(api.dispose);
      final controller = UpdateController(api);
      addTearDown(controller.dispose);

      final result = await controller.check(manual: true);

      expect(result, isNull);
      expect(controller.checkFailed, isTrue);
      expect(controller.checking, isFalse);
    });
  });
}
