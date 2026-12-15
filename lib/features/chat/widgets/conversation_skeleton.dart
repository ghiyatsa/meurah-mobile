import 'package:flutter/material.dart';

import '../../../widgets/meurah_mark.dart';

/// Indikator pemuatan isi percakapan dari riwayat: cukup lambang Meurah
/// yang berdenyut lembut tanpa skeleton statis.
class ConversationSkeleton extends StatelessWidget {
  const ConversationSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: BreathingMark(size: 40));
  }
}
