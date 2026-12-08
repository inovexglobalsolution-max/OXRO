import 'package:oxro/features/home/data/food_preference_store.dart';

/// Diet tag for a dish/product name. Matches the existing name-token rules in
/// [ProductRepo] so classification stays consistent everywhere.
enum FoodDietTag { veg, egg, nonVeg }

const Set<String> eggWords = {'egg', 'eggs', 'omelette', 'omelet', 'bhurji'};

const Set<String> nonVegWords = {
  'chicken',
  'mutton',
  'lamb',
  'goat',
  'beef',
  'pork',
  'fish',
  'prawn',
  'prawns',
  'shrimp',
  'crab',
  'lobster',
  'squid',
  'seafood',
  'kebab',
  'kebabs',
  'tikka',
  'nihari',
  'haleem',
  'keema',
  'kheema',
  'pepperoni',
  'salami',
  'sausage',
  'bacon',
  'ham',
  'meat',
  'meatball',
  'zinger',
  'ilish',
  'mangsho',
  'macher',
  'anchovy',
  'pomfret',
  'surmai',
  'seer',
  'salmon',
  'tuna',
  'sardine',
  'mackerel',
};

FoodDietTag classifyFoodName(String name) {
  final tokens = name.toLowerCase().split(RegExp(r'[^a-z]+'));
  bool has(Set<String> words) => tokens.any(words.contains);
  if (has(eggWords)) return FoodDietTag.egg;
  if (has(nonVegWords)) return FoodDietTag.nonVeg;
  return FoodDietTag.veg;
}

bool isVegFoodName(String name) => classifyFoodName(name) == FoodDietTag.veg;

bool isEggFoodName(String name) => classifyFoodName(name) == FoodDietTag.egg;

bool isNonVegFoodName(String name) => classifyFoodName(name) != FoodDietTag.veg;

/// Whether a product with explicit tags matches a strict food preference.
bool matchesFoodPreference({
  required FoodPreference preference,
  required bool veg,
  bool egg = false,
}) {
  if (preference == FoodPreference.veg) return veg && !egg;
  return !veg; // egg is non-veg
}

/// Matches a free-text food name (categories/suggestions) to a strict mode.
bool matchesFoodNamePreference({
  required FoodPreference preference,
  required String name,
}) {
  final tag = classifyFoodName(name);
  if (preference == FoodPreference.veg) return tag == FoodDietTag.veg;
  return tag != FoodDietTag.veg;
}
