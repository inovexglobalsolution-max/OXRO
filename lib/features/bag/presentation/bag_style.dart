import 'package:flutter/material.dart';

/// Cart-only design tokens from the Stitch screen
/// "Gourmet Cart & Checkout - Refined Edition".
class BagStyle {
  static const font = 'PlusJakartaSans';

  static const bg = Color(0xFFFAF8F5);
  static const surface = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const lineSoft = Color(0xFFF1F5F9);
  static const ink = Color(0xFF0F172A);
  static const slate500 = Color(0xFF64748B);
  static const slate400 = Color(0xFF94A3B8);
  static const slate100 = Color(0xFFF1F5F9);

  static const navy50 = Color(0xFFF0F5FF);
  static const navy100 = Color(0xFFE0EBFE);
  static const navy200 = Color(0xFFBAE0FD);
  static const navy500 = Color(0xFF2563EB);
  static const navy600 = Color(0xFF1D4ED8);
  static const navy700 = Color(0xFF1E40AF);
  static const navy800 = Color(0xFF1E3A8A);
  static const navy900 = Color(0xFF0F2942);
  static const navy950 = Color(0xFF0A192F);

  static const amber = Color(0xFFF59E0B);
  static const amber200 = Color(0xFFFDE68A);
  static const amber300 = Color(0xFFFCD34D);
  static const amber50 = Color(0xFFFFFBEB);
  static const amber100 = Color(0xFFFEF3C7);
  static const gold = Color(0xFFD97706);
  static const goldInk = Color(0xFF92400E);

  static const emerald = Color(0xFF10B981);
  static const emerald50 = Color(0xFFECFDF5);
  static const emerald100 = Color(0xFFD1FAE5);
  static const emerald700 = Color(0xFF047857);
  static const emerald800 = Color(0xFF065F46);
  static const rose = Color(0xFFF43F5E);

  static const card = BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.all(Radius.circular(16)),
    border: Border.fromBorderSide(BorderSide(color: lineSoft)),
    boxShadow: [
      BoxShadow(color: Color(0x140F172A), blurRadius: 18, offset: Offset(0, 8)),
    ],
  );

  static const navyGradient = LinearGradient(
    colors: [navy950, navy900, navy800],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const navyBarGradient = LinearGradient(
    colors: [navy950, navy900, navy800],
  );

  static const amberGradient = LinearGradient(colors: [amber300, amber200]);

  static const smallCartGradient = LinearGradient(
    colors: [amber50, Color(0xFFFFFBF5)],
  );

  static const emeraldGradient = LinearGradient(
    colors: [emerald50, Color(0xFFF0FDF7)],
  );
}
