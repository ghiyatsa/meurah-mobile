import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../../../widgets/avatar.dart';

/// Kaki panel riwayat: masuk dengan Google, atau akun aktif dan tombol
/// keluar.
class HistoryFooter extends StatelessWidget {
  const HistoryFooter({
    super.key,
    required this.user,
    required this.googleAvailable,
    required this.onLogin,
    required this.onSignOut,
  });

  final MeurahUser? user;
  final bool googleAvailable;
  final VoidCallback onLogin;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final current = user;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: current == null ? _guest() : _account(current),
    );
  }

  Widget _guest() => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: googleAvailable ? onLogin : null,
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          Icon(LucideIcons.circleUser, color: AppColors.inkFaint, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Masuk dengan Google',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Simpan riwayat percakapan',
                  style: TextStyle(color: AppColors.inkFaint, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _account(MeurahUser current) => Row(
    children: [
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
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              current.name == null ? 'Akun Google' : current.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.inkFaint, fontSize: 11),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Akun dan keluar',
        onPressed: onSignOut,
        color: AppColors.inkFaint,
        icon: const Icon(LucideIcons.logOut, size: 18),
      ),
    ],
  );
}
