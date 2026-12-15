import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Route halaman dengan transisi pudar + geser tipis.
///
/// Halaman yang masuk bergeser dari kanan (±7% lebar layar) sambil memudar;
/// halaman di bawahnya bergeser berlawanan (±3%) sebagai parallax.
/// Turunan [MaterialPageRoute] agar perilaku platform (termasuk
/// predictive back) tetap bawaan.
class MeurahPageRoute<T> extends MaterialPageRoute<T> {
  MeurahPageRoute({
    required super.builder,
    this.transitionDurationOverride = AppMotion.medium,
  });

  /// Durasi transisi; pemanggil dapat menolkan bila reduced-motion aktif.
  final Duration transitionDurationOverride;

  @override
  Duration get transitionDuration => transitionDurationOverride;

  @override
  Duration get reverseTransitionDuration => transitionDurationOverride;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasized,
      reverseCurve: AppMotion.exit,
    );
    final incoming = Tween<Offset>(
      begin: const Offset(0.07, 0),
      end: Offset.zero,
    ).animate(curved);
    final outgoing = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.03, 0),
    ).animate(secondaryAnimation);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: outgoing,
        child: SlideTransition(position: incoming, child: child),
      ),
    );
  }
}
