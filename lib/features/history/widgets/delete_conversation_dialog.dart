import 'package:flutter/material.dart';

import '../../../meurah_api.dart';

/// Dialog konfirmasi hapus percakapan. Benar bila pengguna memilih hapus.
Future<bool> confirmDeleteConversation(
  BuildContext context,
  ConversationSummary summary,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Hapus percakapan?'),
      content: Text('“${summary.title}” akan dihapus dari riwayat akun Anda.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return confirmed == true;
}
