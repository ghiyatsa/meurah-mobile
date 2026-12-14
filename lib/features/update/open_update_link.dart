import 'package:url_launcher/url_launcher.dart';

/// Buka tautan pembaruan hanya bila mengarah ke situs Meurah.
/// Null bila berhasil, selain itu pesan kesalahan untuk pengguna.
Future<String?> openUpdateLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      !{'http', 'https'}.contains(uri.scheme) ||
      uri.host != 'meurah.ghiyatsa.web.id') {
    return 'Tautan pembaruan tidak valid.';
  }
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return 'Tautan tidak dapat dibuka.';
    }
  } catch (_) {
    return 'Tautan tidak dapat dibuka.';
  }
  return null;
}
