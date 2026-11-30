import 'package:flutter/material.dart';

class OrderDetailsStyle {
  static const navy = Color(0xFF002E69);
  static const ice = Color(0xFFECF0FF);
  static const blue = Color(0xFFADC6FF);
  static const ink = Color(0xFF261814);
  static const muted = Color(0xFF59413A);
  static const green = Color(0xFF15803D);
  static const gold = Color(0xFFF59E0B);
  static const pale = Color(0xFFF6F8FF);

  static const shadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x1A002E69),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 8),
    ),
  ];

  static const card = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(color: Color(0x99ADC6FF))),
    boxShadow: shadows,
  );

  static const pill = BoxDecoration(
    color: ice,
    borderRadius: BorderRadius.all(Radius.circular(99)),
  );

  static TextStyle text(
    double size, {
    Color color = ink,
    bool bold = false,
    double? height,
    bool numbers = false,
  }) {
    return TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      color: color,
      fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
      height: height,
      fontFeatures: numbers ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static String money(int paise, {bool whole = false}) {
    final digits = whole && paise % 100 == 0 ? 0 : 2;
    return '₹${(paise / 100).toStringAsFixed(digits)}';
  }
}

class OrderDashedLine extends CustomPainter {
  const OrderDashedLine();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x80ADC6FF)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + 4).clamp(0.0, size.width).toDouble(), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant OrderDashedLine oldDelegate) => false;
}
