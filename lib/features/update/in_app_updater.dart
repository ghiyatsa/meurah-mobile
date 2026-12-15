import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../meurah_api.dart';

enum UpdateInstallStatus {
  started,
  needsPermission,
  fallbackBrowser,
  cancelled,
  error,
}

class UpdateInstallResult {
  const UpdateInstallResult._(this.status, {this.filePath, this.message});

  const UpdateInstallResult.started() : this._(UpdateInstallStatus.started);
  const UpdateInstallResult.needsPermission(String filePath)
    : this._(UpdateInstallStatus.needsPermission, filePath: filePath);
  const UpdateInstallResult.fallbackBrowser()
    : this._(UpdateInstallStatus.fallbackBrowser);
  const UpdateInstallResult.cancelled() : this._(UpdateInstallStatus.cancelled);
  const UpdateInstallResult.error(String message)
    : this._(UpdateInstallStatus.error, message: message);

  final UpdateInstallStatus status;
  final String? filePath;
  final String? message;
}

/// Pengunduh dan pemasang APK langsung di dalam aplikasi Android.
class InAppUpdater {
  static const _channel = MethodChannel('com.ghiyatsa.meurah_mobile/updater');
  static const _allowedHosts = {'huggingface.co', 'meurah.ghiyatsa.web.id'};

  static bool isTrustedApkUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        _allowedHosts.contains(uri.host);
  }

  static Future<String?> getPrimaryAbi() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getPrimaryAbi');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<UpdateInstallResult> downloadAndInstall(
    AppUpdateInfo info, {
    required void Function(double? progress, int received, int total)
    onProgress,
    bool Function()? isCancelled,
    http.Client? client,
  }) async {
    final apkUrl = info.apkUrl;
    if (kIsWeb || !Platform.isAndroid || !isTrustedApkUrl(apkUrl)) {
      return const UpdateInstallResult.fallbackBrowser();
    }

    final ownedClient = client == null;
    final httpClient = client ?? http.Client();
    File? targetFile;
    IOSink? sink;

    try {
      final version = (info.latestVersion ?? 'latest').replaceAll(
        RegExp(r'[^0-9A-Za-z._-]'),
        '',
      );
      final filePath = await _channel.invokeMethod<String>(
        'getCacheUpdatePath',
        {'fileName': 'meurah-$version.apk'},
      );
      if (filePath == null || filePath.isEmpty) {
        return const UpdateInstallResult.fallbackBrowser();
      }
      targetFile = File(filePath);

      final request = http.Request('GET', Uri.parse(apkUrl!));
      final response = await httpClient
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return UpdateInstallResult.error(
          'Gagal mengunduh pembaruan (HTTP ${response.statusCode}).',
        );
      }

      final total = response.contentLength ?? -1;
      var received = 0;
      var lastReportMs = 0;
      final fileSink = targetFile.openWrite();
      sink = fileSink;

      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 45),
      )) {
        if (isCancelled?.call() == true) {
          await fileSink.close();
          sink = null;
          if (await targetFile.exists()) await targetFile.delete();
          return const UpdateInstallResult.cancelled();
        }
        fileSink.add(chunk);
        received += chunk.length;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastReportMs >= 100 || (total > 0 && received >= total)) {
          lastReportMs = nowMs;
          final progress = total > 0
              ? (received / total).clamp(0.0, 1.0)
              : null;
          onProgress(progress, received, total);
        }
      }

      await fileSink.flush();
      await fileSink.close();
      sink = null;

      final expectedSha = info.apkSha256?.trim().toLowerCase();
      if (expectedSha != null && expectedSha.isNotEmpty) {
        final actualSha = await _channel.invokeMethod<String>('sha256File', {
          'filePath': filePath,
        });
        if (actualSha?.toLowerCase() != expectedSha) {
          if (await targetFile.exists()) await targetFile.delete();
          return const UpdateInstallResult.error(
            'Berkas pembaruan rusak atau tidak sesuai checksum.',
          );
        }
      }

      return await installExisting(filePath);
    } on TimeoutException {
      return const UpdateInstallResult.error(
        'Unduhan terlalu lama merespons. Periksa koneksi internet Anda.',
      );
    } catch (_) {
      return const UpdateInstallResult.error(
        'Gagal mengunduh berkas pembaruan.',
      );
    } finally {
      await sink?.close();
      if (ownedClient) httpClient.close();
    }
  }

  static Future<UpdateInstallResult> installExisting(String filePath) async {
    try {
      final status = await _channel.invokeMethod<String>('installApk', {
        'filePath': filePath,
      });
      if (status == 'needs_permission') {
        return UpdateInstallResult.needsPermission(filePath);
      }
      return const UpdateInstallResult.started();
    } on PlatformException catch (e) {
      return UpdateInstallResult.error(
        e.message ?? 'Pemasang Android tidak dapat dibuka.',
      );
    }
  }
}
