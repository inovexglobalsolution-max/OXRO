import 'package:flutter/foundation.dart';

class DiningRequestStore extends ChangeNotifier {
  DiningRequestStore._();

  static final DiningRequestStore instance = DiningRequestStore._();

  String? dish;
  final Set<String> tags = <String>{};
  String note = '';
  String seating = 'Garden Verandah';

  void save({
    required String? dish,
    required Set<String> tags,
    required String note,
  }) {
    this.dish = dish;
    this.tags
      ..clear()
      ..addAll(tags);
    this.note = note;
    notifyListeners();
  }

  void setSeating(String value) {
    seating = value;
    notifyListeners();
  }

  void reset() {
    dish = null;
    tags.clear();
    note = '';
    seating = 'Garden Verandah';
    notifyListeners();
  }
}
