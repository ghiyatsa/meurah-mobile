import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Lambang Meurah: dua halaman terbuka dengan satu sosok di tengahnya.
class MeurahMark extends StatelessWidget {
  const MeurahMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Meurah',
    image: true,
    child: ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: MeurahMarkPainter(context.appColors.accent),
      ),
    ),
  );
}

/// Lambang yang berdenyut pelan saat menunggu jawaban.
class BreathingMark extends StatefulWidget {
  const BreathingMark({super.key, required this.size});
  final double size;

  @override
  State<BreathingMark> createState() => _BreathingMarkState();
}

class _BreathingMarkState extends State<BreathingMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1).animate(curve),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.9, end: 1).animate(curve),
        child: MeurahMark(size: widget.size),
      ),
    );
  }
}

/// Flutter rendering of the same 24x24 paths used by the web logo.
class MeurahMarkPainter extends CustomPainter {
  const MeurahMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = color;

    final leftPage = Path()
      ..moveTo(11.18, 21.41)
      ..cubicTo(10.07, 20.14, 9.02, 19.23, 7.87, 18.55)
      ..cubicTo(5.99, 17.44, 3.84, 16.95, 1.73, 17.16)
      ..cubicTo(1.52, 17.18, 1.34, 17.19, 1.33, 17.18)
      ..cubicTo(1.32, 17.17, 1.28, 16.66, 1.16, 14.86)
      ..cubicTo(1.07, 13.54, 1, 12.59, 0.91, 11.62)
      ..cubicTo(0.9, 11.46, 0.87, 11.1, 0.85, 10.82)
      ..cubicTo(0.75, 9.61, 0.65, 8.84, 0.48, 7.97)
      ..cubicTo(0.38, 7.44, 0.37, 7.45, 0.69, 7.48)
      ..cubicTo(3.3, 7.65, 5.22, 8.07, 7.09, 8.86)
      ..cubicTo(8.82, 9.6, 10, 10.48, 10.82, 11.65)
      ..cubicTo(11.03, 11.94, 11.33, 12.53, 11.41, 12.79)
      ..cubicTo(11.45, 12.91, 11.46, 13.33, 11.45, 17.32)
      ..lineTo(11.44, 21.72)
      ..close();

    final rightPage = Path()
      ..moveTo(12.41, 17.17)
      ..lineTo(12.42, 12.84)
      ..cubicTo(13.56, 10.19, 16.61, 8.44, 20.98, 7.7)
      ..cubicTo(21.77, 7.57, 23.36, 7.42, 23.52, 7.47)
      ..cubicTo(23.6, 7.5, 23.6, 7.53, 23.52, 7.93)
      ..cubicTo(23.29, 9.06, 23.11, 10.65, 22.96, 12.8)
      ..cubicTo(22.76, 15.76, 22.66, 17.16, 22.64, 17.18)
      ..cubicTo(22.63, 17.19, 22.5, 17.18, 22.35, 17.17)
      ..cubicTo(20.49, 16.94, 18.36, 17.34, 16.53, 18.26)
      ..cubicTo(15.1, 18.97, 13.97, 19.85, 12.64, 21.25)
      ..lineTo(12.41, 21.5)
      ..close();

    final person = Path()
      ..moveTo(11.85, 9.58)
      ..cubicTo(11.53, 8.86, 11.08, 8.29, 10.32, 7.65)
      ..cubicTo(9.24, 6.75, 8.92, 6.14, 8.97, 5.12)
      ..cubicTo(9.05, 3.52, 10.39, 2.28, 12.04, 2.28)
      ..cubicTo(13.7, 2.28, 14.99, 3.59, 14.98, 5.26)
      ..cubicTo(14.98, 6.11, 14.65, 6.76, 13.87, 7.45)
      ..cubicTo(12.95, 8.25, 12.49, 8.8, 12.11, 9.53)
      ..lineTo(11.96, 9.82)
      ..close();

    canvas
      ..drawPath(leftPage, paint)
      ..drawPath(rightPage, paint)
      ..drawPath(person, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(MeurahMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
