import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/meurah_mark.dart';

/// Lembar masuk dari bawah: penjelasan singkat lalu satu tombol Google.
/// Dipakai popup pembuka dan tombol masuk di sidebar.
Future<bool> showLoginSheet(
  BuildContext context, {
  required Future<String?> Function() signIn,
}) async {
  if (!context.mounted) return false;
  final signedIn = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: context.appColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      var busy = false;
      String? error;
      return StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> submit() async {
            setSheetState(() {
              busy = true;
              error = null;
            });
            final message = await signIn();
            if (!sheetContext.mounted) return;
            if (message == null) {
              Navigator.pop(sheetContext, true);
            } else {
              setSheetState(() {
                busy = false;
                error = message.isEmpty ? null : message;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              12,
              24,
              24 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                const MeurahMark(size: 34),
                const SizedBox(height: 16),
                const Text(
                  'Masuk ke Meurah',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'GoogleSans',
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Riwayat percakapan tersimpan dan bisa dibuka lagi dari perangkat lain.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.appColors.inkSoft,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.appColors.danger,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: busy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: context.appColors.onAccent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text('Menghubungkan…'),
                            ],
                          )
                        : const Text('Masuk dengan Google'),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.pop(sheetContext, false),
                  child: const Text('Nanti'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  return signedIn == true;
}
