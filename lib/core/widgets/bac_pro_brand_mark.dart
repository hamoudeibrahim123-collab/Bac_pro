import 'package:flutter/material.dart';

class BacProBrandMark extends StatelessWidget {
  const BacProBrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BacProBrandPainter()),
    );
  }
}

class _BacProBrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    final r = 18 * s;

    final bg = Paint()..color = const Color(0xFF0B2747);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
      bg,
    );

    final sun = Paint()..color = const Color(0xFFF6C85F);
    canvas.drawCircle(Offset(50 * s, 47 * s), 27 * s, sun);

    final mountain = Path()
      ..moveTo(7 * s, 78 * s)
      ..lineTo(31 * s, 49 * s)
      ..lineTo(40 * s, 56 * s)
      ..lineTo(57 * s, 32 * s)
      ..lineTo(73 * s, 58 * s)
      ..lineTo(82 * s, 50 * s)
      ..lineTo(98 * s, 80 * s)
      ..close();
    canvas.drawPath(mountain, Paint()..color = const Color(0xFF6D8295));

    final snow = Path()
      ..moveTo(17 * s, 74 * s)
      ..lineTo(31 * s, 57 * s)
      ..lineTo(39 * s, 63 * s)
      ..lineTo(56 * s, 39 * s)
      ..lineTo(65 * s, 55 * s)
      ..lineTo(55 * s, 51 * s)
      ..lineTo(47 * s, 63 * s)
      ..lineTo(39 * s, 58 * s)
      ..lineTo(28 * s, 74 * s)
      ..close();
    canvas.drawPath(snow, Paint()..color = const Color(0xFFF7FBFF));

    final cap = Paint()
      ..color = const Color(0xFF17304D)
      ..style = PaintingStyle.fill;
    final capPath = Path()
      ..moveTo(28 * s, 27 * s)
      ..lineTo(50 * s, 18 * s)
      ..lineTo(73 * s, 27 * s)
      ..lineTo(50 * s, 37 * s)
      ..close();
    canvas.drawPath(capPath, Paint()..color = const Color(0xFFF7E6A2));
    final capInner = Path()
      ..moveTo(35 * s, 30 * s)
      ..lineTo(50 * s, 37 * s)
      ..lineTo(66 * s, 30 * s)
      ..lineTo(66 * s, 39 * s)
      ..cubicTo(57 * s, 46 * s, 43 * s, 46 * s, 35 * s, 39 * s)
      ..close();
    canvas.drawPath(capInner, cap);

    final telescope = Paint()
      ..color = const Color(0xFFB9C9D8)
      ..strokeWidth = 8 * s
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(52 * s, 62 * s);
    canvas.rotate(-0.42);
    canvas.drawLine(
      Offset(15 * s, 0),
      Offset(-27 * s, 0),
      telescope,
    );
    canvas.drawLine(
      Offset(15 * s, 0),
      Offset(27 * s, 0),
      Paint()
        ..color = const Color(0xFF8FA6B9)
        ..strokeWidth = 12 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(27 * s, 0),
      7 * s,
      Paint()..color = const Color(0xFF193654),
    );
    canvas.restore();

    final tripod = Paint()
      ..color = const Color(0xFFAFC0D0)
      ..strokeWidth = 4 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(50 * s, 68 * s),
      Offset(42 * s, 94 * s),
      tripod,
    );
    canvas.drawLine(
      Offset(50 * s, 68 * s),
      Offset(50 * s, 95 * s),
      tripod,
    );
    canvas.drawLine(
      Offset(50 * s, 68 * s),
      Offset(59 * s, 94 * s),
      tripod,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
