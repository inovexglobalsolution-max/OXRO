import 'package:oxro/features/home/data/food_diet.dart';
import 'package:oxro/features/home/data/food_preference_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';

/// Shared strict-mode predicates for food items. Used by home sections that
/// are not already routed through [filterRestaurants]/[_pool] filtering.
bool productMatchesFoodFilter(Product p, FoodPreference? preference) {
  if (preference == null) return true;
  return matchesFoodPreference(preference: preference, veg: p.veg, egg: p.egg);
}

List<Product> filterProductsByPreference(
  Iterable<Product> items,
  FoodPreference? preference,
) {
  return items.where((p) => productMatchesFoodFilter(p, preference)).toList();
}

List<Product> filterHomeDealProducts(FoodPreference? preference) {
  return filterProductsByPreference(homeDeals, preference);
}

bool restaurantMatchesPreference(Restaurant r, FoodPreference? preference) {
  if (preference == null) return true;
  if (preference == FoodPreference.veg) return r.hasVegDish;
  return r.hasNonVegDish;
}

List<Restaurant> filterRestaurantsByPreference(
  Iterable<Restaurant> items,
  FoodPreference? preference,
) {
  return items
      .where((r) => restaurantMatchesPreference(r, preference))
      .toList();
}

List<RestaurantCollection> filterCollectionsByPreference(
  Iterable<RestaurantCollection> items,
  FoodPreference? preference,
) {
  if (preference == null) return items.toList();
  return items
      .map(
        (c) => RestaurantCollection(
          title: c.title,
          subtitle: c.subtitle,
          restaurants: filterRestaurantsByPreference(c.restaurants, preference),
        ),
      )
      .where((c) => c.restaurants.isNotEmpty)
      .toList();
}

List<String> filterFoodNamesByPreference(
  Iterable<String> names,
  FoodPreference? preference,
) {
  if (preference == null) return names.toList();
  return names
      .where((n) => matchesFoodNamePreference(preference: preference, name: n))
      .toList();
}
