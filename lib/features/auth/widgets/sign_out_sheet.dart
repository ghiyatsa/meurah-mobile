import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../../../widgets/avatar.dart';

/// Lembar konfirmasi keluar. Tetap terbuka sampai proses selesai; benar
/// bila pengguna memilih keluar.
Future<bool> showSignOutSheet(
  BuildContext context, {
  required MeurahUser user,
  required Future<void> Function() signOut,
}) async {
  if (!context.mounted) return false;
  final signedOut = await showModalBottomSheet<bool>(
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
            try {
              await signOut();
              if (!sheetContext.mounted) return;
              Navigator.pop(sheetContext, true);
            } catch (exception) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                busy = false;
                error = friendlyErrorMessage(exception);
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
                const SizedBox(height: 22),
                Avatar(name: user.name ?? user.email, picture: user.picture),
                const SizedBox(height: 12),
                Text(
                  user.name ?? user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (user.name != null)
                  Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.appColors.inkFaint,
                      fontSize: 12,
                    ),
                  ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.appColors.danger,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: context.appColors.dangerWash,
                      foregroundColor: context.appColors.danger,
                      disabledBackgroundColor: context.appColors.surfaceTwo,
                      disabledForegroundColor: context.appColors.inkFaint,
                      minimumSize: const Size.fromHeight(48),
                      elevation: 0,
                    ),
                    child: busy
                        ? SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.appColors.danger,
                            ),
                          )
                        : const Text('Keluar dari akun'),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.pop(sheetContext, false),
                  child: const Text('Batal'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  return signedOut == true;
}
