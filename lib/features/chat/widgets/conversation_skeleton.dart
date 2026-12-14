import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';

/// Kerangka isi percakapan saat riwayat sedang diambil: bentuk giliran
/// tanya-jawab, supaya layar tidak melompat saat isinya tiba.
class ConversationSkeleton extends StatelessWidget {
  const ConversationSkeleton({super.key});

  static const _answerWidths = [0.94, 0.88, 0.91, 0.56];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat percakapan',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: _Bar(width: 288, height: 38, color: AppColors.surfaceTwo),
          ),
          const SizedBox(height: 24),
          for (final width in _answerWidths)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: width,
                child: const _Bar(height: 12, color: AppColors.line),
              ),
            ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: _Bar(width: 208, height: 38, color: AppColors.surfaceTwo),
          ),
          const SizedBox(height: 24),
          for (final width in [0.9, 0.72])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: width,
                child: const _Bar(height: 12, color: AppColors.line),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({this.width, required this.height, required this.color});

  final double? width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(height > 20 ? 14 : 4),
    ),
  );
}
