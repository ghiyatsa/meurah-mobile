import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../widgets/meurah_mark.dart';

/// Kerangka isi percakapan saat riwayat sedang diambil: hanya lambang Meurah
/// di tengah area percakapan, bukan full page, supaya konten yang ada tidak
/// digeser.
class ConversationSkeleton extends StatelessWidget {
  const ConversationSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MeurahMark(size: 40),
          const SizedBox(height: 12),
          const Text(
            'Memuat percakapan…',
            style: TextStyle(
              color: AppColors.inkFaint,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
