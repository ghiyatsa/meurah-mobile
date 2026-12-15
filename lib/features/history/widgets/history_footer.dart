import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../../../widgets/avatar.dart';

/// Kontainer akun di kaki sidebar: masuk/profil, pengaturan, dan keluar.
class HistoryFooter extends StatelessWidget {
  const HistoryFooter({
    super.key,
    required this.user,
    required this.googleAvailable,
    required this.onLogin,
    required this.onSignOut,
    required this.onSettings,
  });

  final MeurahUser? user;
  final bool googleAvailable;
  final VoidCallback onLogin;
  final VoidCallback onSignOut;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final current = user;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: current == null ? _guest(context) : _account(context, current),
    );
  }

  Widget _guest(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: googleAvailable ? onLogin : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                Icon(
                  LucideIcons.circleUser,
                  color: context.appColors.inkFaint,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Masuk dengan Google',
                        style: TextStyle(
                          color: context.appColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Simpan riwayat percakapan',
                        style: TextStyle(
                          color: context.appColors.inkFaint,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: 'Pengaturan',
        onPressed: onSettings,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(44),
          foregroundColor: context.appColors.inkFaint,
        ),
        icon: const Icon(LucideIcons.settings, size: 18),
      ),
    ],
  );

  Widget _account(BuildContext context, MeurahUser current) => Row(
    children: [
      const SizedBox(width: 4),
      Avatar(name: current.name ?? current.email, picture: current.picture),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              current.name ?? current.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              current.name == null ? 'Akun Google' : current.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.appColors.inkFaint, fontSize: 11),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Pengaturan',
        onPressed: onSettings,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(40),
          foregroundColor: context.appColors.inkFaint,
        ),
        icon: const Icon(LucideIcons.settings, size: 18),
      ),
      IconButton(
        tooltip: 'Keluar dari akun',
        onPressed: onSignOut,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(40),
          foregroundColor: context.appColors.inkFaint,
        ),
        icon: const Icon(LucideIcons.logOut, size: 18),
      ),
    ],
  );
}
