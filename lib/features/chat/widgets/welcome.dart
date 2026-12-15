import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../app/copy.dart';
import '../../../widgets/meurah_mark.dart';

/// Layar muka: sapaan harian dan contoh pertanyaan.
class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.sending, required this.onExample});

  final bool sending;
  final ValueChanged<String> onExample;

  static const examples = [
    'Bagaimana prosedur pengisian KRS bagi mahasiswa aktif?',
    'Apa syarat mengajukan cuti akademik?',
    'Kapan batas akhir pembayaran UKT?',
    'Apa saja syarat kelulusan dan yudisium?',
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight - 48),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo masuk sekali tiap layar muka tampil: pudar naik
                  // pelan, dihormati oleh reduced-motion lewat AppMotion.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: AppMotion.duration(context, AppMotion.medium),
                    curve: AppMotion.enter,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.scale(
                        scale: 0.9 + 0.1 * t,
                        child: child,
                      ),
                    ),
                    child: const MeurahMark(size: 28),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    greetingForToday(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.appColors.ink,
                      fontFamily: 'GoogleSans',
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < examples.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _ExampleRow(
                          text: examples[i],
                          enabled: !sending,
                          onTap: () => onExample(examples[i]),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExampleRow extends StatelessWidget {
  const _ExampleRow({
    required this.text,
    required this.enabled,
    required this.onTap,
  });

  final String text;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.appColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: context.appColors.inkSoft,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                LucideIcons.arrowUpRight,
                size: 16,
                color: context.appColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
