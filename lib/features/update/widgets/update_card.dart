import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';

/// Kartu pembaruan di panel riwayat: opsional atau wajib.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key, required this.info, required this.onTap});
  final AppUpdateInfo info;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final required = info.required;
    final color = required
        ? context.appColors.danger
        : context.appColors.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Material(
        color: required
            ? context.appColors.dangerWash
            : context.appColors.accentWash,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onTap(info.downloadUrl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Icon(
                  required ? LucideIcons.triangleAlert : LucideIcons.info,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        required
                            ? 'Pembaruan diperlukan'
                            : 'Pembaruan tersedia',
                        style: TextStyle(
                          color: color,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        info.message,
                        style: TextStyle(
                          color: context.appColors.inkSoft,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: context.appColors.inkFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
