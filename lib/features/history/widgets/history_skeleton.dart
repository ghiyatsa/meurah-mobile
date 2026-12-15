import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/shimmer.dart';

/// Kerangka daftar riwayat: bentuk yang sama dengan baris asli supaya
/// panel tidak melompat saat isinya tiba.
class HistorySkeleton extends StatelessWidget {
  const HistorySkeleton({super.key});

  static const _widths = [0.8, 0.6, 0.92, 0.66, 0.84, 0.74];

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 64,
              height: 10,
              margin: const EdgeInsets.only(left: 8, bottom: 12),
              decoration: BoxDecoration(
                color: context.appColors.line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            for (final width in _widths)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: width,
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: context.appColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
