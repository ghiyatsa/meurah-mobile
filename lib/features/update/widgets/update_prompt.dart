import 'package:flutter/material.dart';

import '../../../meurah_api.dart';

/// Dialog penawaran pembaruan sekali per peluncuran.
Future<void> showUpdatePrompt(
  BuildContext context,
  AppUpdateInfo info, {
  required Future<void> Function(String url) onConfirm,
}) async {
  final update = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(info.required ? 'Pembaruan diperlukan' : 'Pembaruan tersedia'),
      content: Text(info.message),
      actions: [
        if (!info.required)
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nanti'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Perbarui'),
        ),
      ],
    ),
  );
  if (update == true) await onConfirm(info.downloadUrl);
}
