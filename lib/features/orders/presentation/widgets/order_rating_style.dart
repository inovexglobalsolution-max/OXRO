import 'package:flutter/material.dart';

class OrderRatingStyle {
  static const navy = Color(0xFF002E69);
  static const ice = Color(0xFFECF0FF);
  static const blueLine = Color(0xFFADC6FF);
  static const green = Color(0xFF15803D);
  static const gold = Color(0xFFF59E0B);
  static const ink = Color(0xFF261814);
  static const muted = Color(0xFF59413A);
  static const outline = Color(0xFF8D7168);
  static const pale = Color(0xFFF5F7FF);

  static const card = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(24)),
    border: Border.fromBorderSide(BorderSide(color: Color(0x99ADC6FF))),
    boxShadow: [
      BoxShadow(color: Color(0x14002E69), blurRadius: 20, offset: Offset(0, 8)),
    ],
  );

  static const sheet = BoxDecoration(
    color: ice,
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    border: Border(top: BorderSide(color: Color(0x99ADC6FF))),
    boxShadow: [
      BoxShadow(
        color: Color(0x24002E69),
        blurRadius: 30,
        offset: Offset(0, -10),
      ),
    ],
  );

  static const chip = BoxDecoration(
    color: ice,
    borderRadius: BorderRadius.all(Radius.circular(99)),
  );

  static const labels = <int, String>{
    1: 'Disappointing',
    2: 'Could be better',
    3: 'Good & Tasty',
    4: 'Superb & Delicious!',
    5: 'Extraordinary! Loved it!',
  };

  static const partnerLabels = <int, String>{
    1: 'Poor',
    2: 'Fair',
    3: 'Good',
    4: 'Very Good',
    5: 'Loved it!',
  };

  static const compliments = <String>[
    'Piping Hot',
    'Authentic Taste',
    'Good Portion',
    'Perfect Spices',
  ];

  static TextStyle text(
    double size, {
    Color color = ink,
    FontWeight weight = FontWeight.w400,
    double height = 1.35,
  }) {
    return TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
    );
  }

  static String slug(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}
