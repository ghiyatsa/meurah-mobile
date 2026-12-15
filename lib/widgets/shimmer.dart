import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Kilau tipis yang bergerak dari kiri ke kanan di atas kerangka abu-abu.
///
/// Dipakai kerangka riwayat dan percakapan supaya "sedang memuat" terbaca
/// sebagai gerakan halus, bukan blok abu-abu yang membeku.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pengguna yang meminta gerak minimal cukup melihat kerangka diam.
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            context.appColors.line,
            context.appColors.surfaceSoft,
            context.appColors.line,
          ],
          stops: const [0.0, 0.5, 1.0],
          transform: _SlideGradient(_controller.value),
        ).createShader(bounds),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Geser gradien sejauh dua lebar area agar kilau melintas penuh.
class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress);

  final double progress;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final width = bounds.width;
    return Matrix4.translationValues(width * (progress * 2 - 1), 0, 0);
  }
}
