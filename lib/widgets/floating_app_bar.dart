import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Bilah atas mengambang yang dipakai bersama halaman utama dan pengaturan:
/// pil putih di atas konten dengan sudut penuh dan bayangan tipis.
class FloatingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const FloatingAppBar({
    super.key,
    required this.leading,
    required this.title,
    this.trailing,
    this.pillKey,
  });

  final Widget leading;
  final Widget title;
  final Widget? trailing;

  /// Kunci pil untuk mengukur posisinya (tepi bawah pill dari layar).
  final Key? pillKey;

  static const double barHeight = 56;
  static const double topMargin = 8;
  static const double horizontalMargin = 12;

  @override
  Size get preferredSize => const Size.fromHeight(barHeight + topMargin);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          horizontalMargin,
          topMargin,
          horizontalMargin,
          0,
        ),
        child: Container(
          key: pillKey,
          height: barHeight,
          decoration: BoxDecoration(
            color: context.appColors.surface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(barHeight / 2),
            border: Border.all(color: context.appColors.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A101828),
                blurRadius: 12,
                offset: Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 4),
              Expanded(child: title),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
