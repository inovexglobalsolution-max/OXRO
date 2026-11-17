import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/data/dish_short_names.dart';

void main() {
  test('dataset covers at least 100 dish mappings', () {
    expect(dishShortNames.length, greaterThanOrEqualTo(100));
  });

  test('every dataset entry maps to a short, non-empty, two-word-max name', () {
    dishShortNames.forEach((input, expected) {
      expect(expected.trim(), isNotEmpty);
      expect(
        expected.split(' ').length,
        lessThanOrEqualTo(2),
        reason: '"$expected" for "$input" is longer than two words',
      );
      expect(expected.contains('…'), isFalse);
      expect(
        shortDishName(input),
        expected,
        reason: 'exact alias failed for "$input"',
      );
    });
  });

  test('long product names convert to recognizable short names', () {
    const cases = <String, String>{
      'Special Chicken Biryani': 'Biryani',
      'Chicken Dum Biryani': 'Biryani',
      'Hyderabadi Special Biryani': 'Biryani',
      'Tandoori Chicken': 'Tandoori',
      'Peri Peri Chicken': 'Chicken',
      'Chicken Fried Rice': 'Fried Rice',
      'Schezwan Fried Rice': 'Fried Rice',
      'Masala Dosa': 'Dosa',
      'Ghee Roast Dosa': 'Dosa',
      'Mini Idli': 'Idli',
      'Sambar Idli': 'Idli',
      'Ven Pongal': 'Pongal',
      'Sweet Pongal': 'Pongal',
      'Plain Parotta': 'Parotta',
      'Kothu Parotta': 'Parotta',
      'Chicken Noodles': 'Noodles',
      'Veg Meals': 'Meals',
      'Chicken Burger': 'Burger',
      'Cheese Pizza': 'Pizza',
      'Chocolate Ice Cream': 'Ice Cream',
    };
    cases.forEach((input, expected) {
      expect(shortDishName(input), expected, reason: 'for "$input"');
    });
  });

  test('normalization is case, punctuation and whitespace insensitive', () {
    expect(shortDishName('  HYDERABADI   Special--Biryani!! '), 'Biryani');
    expect(shortDishName('chicken...fried   rice'), 'Fried Rice');
    expect(shortDishName('GHEE ROAST   DOSA'), 'Dosa');
  });

  test('keyword fallback handles unmapped long names', () {
    expect(shortDishName('Royal Family Pack Chicken Dum Biryani'), 'Biryani');
    expect(shortDishName('Smoky Tandoori Wings Platter'), 'Tandoori');
    expect(shortDishName('Loaded Farmhouse Cheese Pizza'), 'Pizza');
    expect(shortDishName('Crispy Zinger Burger Meal'), 'Burger');
  });

  test('fallback never exceeds two words', () {
    for (final input in [
      'Squidgy Mystery Platter Supreme Deluxe',
      'Amma Homestyle Kitchen Signature Creation',
      'xx',
    ]) {
      expect(
        shortDishName(input).split(' ').length,
        lessThanOrEqualTo(2),
        reason: 'for "$input"',
      );
    }
  });

  test('empty input falls back gracefully', () {
    expect(shortDishName('   '), '');
  });
}
