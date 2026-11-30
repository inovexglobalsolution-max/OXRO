import 'package:flutter/material.dart';

class OrderHistoryStyle {
  static const navy = Color(0xFF002E69);
  static const blueTint = Color(0xFFECF0FF);
  static const border = Color(0xFFE1BFB5);
  static const ink = Color(0xFF261814);
  static const muted = Color(0xFF59413A);
  static const green = Color(0xFF15803D);
  static const gold = Color(0xFFF59E0B);
  static const peach = Color(0xFFFFF1ED);
  static const surface = Color(0xFFFFF8F6);
  static const danger = Color(0xFFBA1A1A);
  static const palePeach = Color(0xFFF7DDD6);
  static const amberInk = Color(0xFF904D00);

  static const shadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x14002E69),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 8),
    ),
  ];

  static const headerDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [blueTint, Colors.white],
    ),
  );

  static const cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(color: border)),
    boxShadow: shadows,
  );

  static const searchDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(12)),
    border: Border.fromBorderSide(BorderSide(color: border)),
    boxShadow: shadows,
  );

  static BoxDecoration chip(bool selected) => BoxDecoration(
    color: selected ? blueTint : Colors.white,
    borderRadius: BorderRadius.circular(99),
    border: Border.all(color: selected ? navy : border),
  );

  static ButtonStyle navyButton = FilledButton.styleFrom(
    backgroundColor: navy,
    foregroundColor: Colors.white,
    disabledBackgroundColor: palePeach,
    disabledForegroundColor: muted,
    minimumSize: const Size(0, 32),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: text(12, bold: true),
  );

  static TextStyle text(
    double size, {
    Color color = ink,
    bool bold = false,
    double? height,
  }) {
    return TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      color: color,
      fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
      height: height,
    );
  }
}

class HistoryDashedBorder extends CustomPainter {
  const HistoryDashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = OrderHistoryStyle.border
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      final end = (x + 4).clamp(0.0, size.width).toDouble();
      canvas.drawLine(Offset(x, 0), Offset(end, 0), paint);
      canvas.drawLine(Offset(x, size.height), Offset(end, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant HistoryDashedBorder oldDelegate) => false;
}
