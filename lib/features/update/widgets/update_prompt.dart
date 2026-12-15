import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../in_app_updater.dart';

enum _PromptStage { ready, downloading, needsPermission, error }

/// Dialog penawaran dan pengunduhan pembaruan langsung di dalam aplikasi.
Future<void> showUpdatePrompt(
  BuildContext context,
  AppUpdateInfo info, {
  required Future<void> Function(String url) onFallbackBrowser,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: !info.required,
    builder: (dialogContext) {
      var stage = _PromptStage.ready;
      var cancelled = false;
      double? progress;
      var receivedBytes = 0;
      var totalBytes = -1;
      String? downloadedPath;
      String? errorMessage;

      return StatefulBuilder(
        builder: (context, setDialogState) {
          final required = info.required;
          final color = required
              ? context.appColors.danger
              : context.appColors.accent;
          final canInApp = InAppUpdater.isTrustedApkUrl(info.apkUrl);

          Future<void> startUpdate() async {
            if (!canInApp) {
              if (!required && dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
              await onFallbackBrowser(info.downloadUrl);
              return;
            }
            setDialogState(() {
              stage = _PromptStage.downloading;
              cancelled = false;
              progress = null;
              receivedBytes = 0;
              totalBytes = -1;
              errorMessage = null;
            });

            final result = await InAppUpdater.downloadAndInstall(
              info,
              isCancelled: () => cancelled,
              onProgress: (p, received, total) {
                if (!dialogContext.mounted) return;
                setDialogState(() {
                  progress = p;
                  receivedBytes = received;
                  totalBytes = total;
                });
              },
            );

            if (!dialogContext.mounted) return;
            switch (result.status) {
              case UpdateInstallStatus.started:
                if (!required) {
                  Navigator.pop(dialogContext);
                } else {
                  setDialogState(() => stage = _PromptStage.ready);
                }
                break;
              case UpdateInstallStatus.needsPermission:
                setDialogState(() {
                  stage = _PromptStage.needsPermission;
                  downloadedPath = result.filePath;
                });
                break;
              case UpdateInstallStatus.fallbackBrowser:
                if (!required) Navigator.pop(dialogContext);
                await onFallbackBrowser(info.downloadUrl);
                break;
              case UpdateInstallStatus.cancelled:
                if (!required) {
                  Navigator.pop(dialogContext);
                } else {
                  setDialogState(() => stage = _PromptStage.ready);
                }
                break;
              case UpdateInstallStatus.error:
                setDialogState(() {
                  stage = _PromptStage.error;
                  errorMessage =
                      result.message ?? 'Gagal memperbarui aplikasi.';
                });
                break;
            }
          }

          Future<void> retryInstall() async {
            final path = downloadedPath;
            if (path == null) {
              await startUpdate();
              return;
            }
            final result = await InAppUpdater.installExisting(path);
            if (!dialogContext.mounted) return;
            if (result.status == UpdateInstallStatus.started) {
              if (!required) Navigator.pop(dialogContext);
            } else if (result.status == UpdateInstallStatus.error) {
              setDialogState(() {
                stage = _PromptStage.error;
                errorMessage = result.message;
              });
            }
          }

          final canPop = !required && stage != _PromptStage.downloading;

          return PopScope(
            canPop: canPop,
            child: AlertDialog(
              icon: Icon(
                required
                    ? LucideIcons.triangleAlert
                    : LucideIcons.arrowUpCircle,
                color: stage == _PromptStage.error
                    ? context.appColors.danger
                    : color,
                size: 28,
              ),
              title: Text(switch (stage) {
                _PromptStage.downloading => 'Mengunduh pembaruan…',
                _PromptStage.needsPermission => 'Izin pemasangan diperlukan',
                _PromptStage.error => 'Pembaruan gagal',
                _PromptStage.ready =>
                  required ? 'Pembaruan diperlukan' : 'Pembaruan tersedia',
              }),
              content: switch (stage) {
                _PromptStage.ready => Text(
                  info.message,
                  style: TextStyle(
                    color: context.appColors.inkSoft,
                    height: 1.5,
                  ),
                ),
                _PromptStage.downloading => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      color: context.appColors.accent,
                      backgroundColor: context.appColors.surfaceTwo,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _progressLabel(progress, receivedBytes, totalBytes),
                      style: TextStyle(
                        color: context.appColors.inkSoft,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                _PromptStage.needsPermission => Text(
                  'Aktifkan izin "Izinkan dari sumber ini" untuk Meurah di Pengaturan, lalu ketuk Pasang sekarang.',
                  style: TextStyle(
                    color: context.appColors.inkSoft,
                    height: 1.5,
                  ),
                ),
                _PromptStage.error => Text(
                  errorMessage ?? 'Gagal mengunduh pembaruan.',
                  style: TextStyle(
                    color: context.appColors.danger,
                    height: 1.5,
                  ),
                ),
              },
              actions: switch (stage) {
                _PromptStage.ready => [
                  if (!required)
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        foregroundColor: context.appColors.inkSoft,
                      ),
                      child: const Text('Nanti'),
                    ),
                  FilledButton.icon(
                    onPressed: () => unawaited(startUpdate()),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(112, 44),
                      backgroundColor: context.appColors.accent,
                    ),
                    icon: const Icon(LucideIcons.download, size: 17),
                    label: const Text('Perbarui'),
                  ),
                ],
                _PromptStage.downloading => [
                  TextButton(
                    onPressed: () => setDialogState(() => cancelled = true),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 44),
                      foregroundColor: context.appColors.inkSoft,
                    ),
                    child: const Text('Batal'),
                  ),
                ],
                _PromptStage.needsPermission => [
                  if (!required)
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        foregroundColor: context.appColors.inkSoft,
                      ),
                      child: const Text('Nanti'),
                    ),
                  FilledButton(
                    onPressed: () => unawaited(retryInstall()),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(124, 44),
                      backgroundColor: context.appColors.accent,
                    ),
                    child: const Text('Pasang sekarang'),
                  ),
                ],
                _PromptStage.error => [
                  if (!required)
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        foregroundColor: context.appColors.inkSoft,
                      ),
                      child: const Text('Tutup'),
                    ),
                  TextButton(
                    onPressed: () {
                      if (!required) Navigator.pop(dialogContext);
                      unawaited(onFallbackBrowser(info.downloadUrl));
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size(84, 44),
                      foregroundColor: context.appColors.inkSoft,
                    ),
                    child: const Text('Peramban'),
                  ),
                  FilledButton(
                    onPressed: () => unawaited(startUpdate()),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 44),
                      backgroundColor: context.appColors.accent,
                    ),
                    child: const Text('Coba lagi'),
                  ),
                ],
              },
            ),
          );
        },
      );
    },
  );
}

String _progressLabel(double? progress, int received, int total) {
  final receivedMb = (received / (1024 * 1024)).toStringAsFixed(1);
  if (total > 0 && progress != null) {
    final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
    final pct = (progress * 100).round();
    return '$pct% ($receivedMb MB / $totalMb MB)';
  }
  return received > 0 ? '$receivedMb MB diunduh…' : 'Menyiapkan unduhan…';
}
