import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/orders/data/delivery_instructions.dart';

/// Local mirror of saved delivery instructions. The backend remains the
/// source of truth; this keeps instructions visible offline and after restart.
class DeliveryInstructionsStore extends ChangeNotifier {
  DeliveryInstructionsStore._();

  static final instance = DeliveryInstructionsStore._();

  static const _key = 'oxro_delivery_instructions_v1';

  final Map<String, DeliveryInstructions> _items = {};

  bool _loaded = false;

  DeliveryInstructions get(String orderId) =>
      _items[orderId] ?? const DeliveryInstructions();

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      decoded.forEach((key, value) {
        _items['$key'] = DeliveryInstructions.fromJson(value);
      });
      notifyListeners();
    } catch (e) {
      debugPrint('DeliveryInstructionsStore.load: $e');
    }
  }

  Future<void> apply(String orderId, DeliveryInstructions details) async {
    _items[orderId] = details;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _items.map((key, value) => MapEntry(key, value.toJson())),
      );
      await prefs.setString(_key, encoded);
    } catch (e) {
      debugPrint('DeliveryInstructionsStore.apply: $e');
    }
  }

  static void resetForTests() {
    instance._items.clear();
    instance._loaded = false;
  }
}
