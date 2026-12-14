import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meurah_mobile/meurah_api.dart';

void main() {
  test('versi aplikasi dikirim sebagai query, bukan bagian path', () async {
    late Uri requested;
    final api = MeurahApi(
      client: MockClient((request) async {
        requested = request.url;
        return http.Response('{"update":null}', 200);
      }),
    );
    addTearDown(api.dispose);

    await api.fetchAppUpdateInfo('1.2.7');

    expect(requested.path, endsWith('/app/update'));
    expect(requested.queryParameters['version'], '1.2.7');
  });

  test('limit riwayat dikirim sebagai query, bukan seluruh riwayat', () async {
    late Uri requested;
    final api = MeurahApi(
      client: MockClient((request) async {
        requested = request.url;
        return http.Response('{"conversations":[]}', 200);
      }),
    );
    addTearDown(api.dispose);

    await api.listConversations(limit: 5);

    expect(requested.path, endsWith('/conversations'));
    expect(requested.queryParameters['limit'], '5');
  });
}
