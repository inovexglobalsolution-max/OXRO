import 'package:flutter/material.dart';

/// Tokens extracted from the Stitch "Food Delivery Rating System" screens.
class RatingPalette {
  static const primary = Color(0xFF9D4300);
  static const primaryContainer = Color(0xFFF97316);
  static const primaryFixed = Color(0xFFFFDBCA);
  static const onPrimaryFixed = Color(0xFF341100);
  static const onPrimary = Colors.white;
  static const tertiary = Color(0xFF855300);
  static const tertiaryFixed = Color(0xFFFFDDB8);
  static const onTertiaryFixed = Color(0xFF2A1700);
  static const secondary = Color(0xFF006C49);
  static const secondaryContainer = Color(0xFF6CF8BB);
  static const onSecondaryContainer = Color(0xFF00714D);
  static const surface = Color(0xFFF9F9FF);
  static const surfaceLow = Color(0xFFF0F3FF);
  static const surfaceContainer = Color(0xFFE7EEFF);
  static const surfaceLowest = Colors.white;
  static const onSurface = Color(0xFF111C2D);
  static const onSurfaceVariant = Color(0xFF584237);
  static const outlineVariant = Color(0xFFE0C0B1);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);

  static const headline = TextStyle(
    fontFamily: 'Epilogue',
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w600,
    color: onSurface,
  );

  static const headlineMd = TextStyle(
    fontFamily: 'Epilogue',
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w600,
    color: onSurface,
  );

  static const body = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 14,
    height: 20 / 14,
    color: onSurface,
  );

  static const bodySm = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 12,
    height: 16 / 12,
    color: onSurfaceVariant,
  );

  static const label = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.02,
    fontWeight: FontWeight.w600,
    color: onSurface,
  );

  static const labelSm = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 10,
    height: 12 / 10,
    letterSpacing: 0.04,
    fontWeight: FontWeight.w700,
  );
}
