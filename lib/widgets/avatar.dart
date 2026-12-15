import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Foto akun bulat dengan inisial sebagai cadangan.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.picture});
  final String name;
  final String? picture;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final fallback = Container(
      color: context.appColors.surfaceTwo,
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(color: context.appColors.inkSoft, fontSize: 13),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: 36,
        child: picture == null || picture!.isEmpty
            ? fallback
            : Image.network(
                picture!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
