/// Maps long catalogue dish names to the short, recognisable name shown in
/// the home search bar hint (e.g. "Hyderabadi Special Chicken Biryani" is
/// displayed as "Biryani"). Display-only — database/product names are never
/// changed.
library;

/// Normalises a dish name: lowercase, punctuation collapsed to single
/// spaces, edges trimmed.
String normalizeDishName(String raw) {
  final cleaned = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  return cleaned.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// Exact aliases for long product names → short display name.
const Map<String, String> dishShortNames = {
  // Biryani
  'chicken biryani': 'Biryani',
  'chicken dum biryani': 'Biryani',
  'dum biryani': 'Biryani',
  'hyderabadi special biryani': 'Biryani',
  'hyderabadi chicken biryani': 'Biryani',
  'hyderabadi mutton biryani': 'Biryani',
  'mutton biryani': 'Biryani',
  'lamb biryani': 'Biryani',
  'egg biryani': 'Biryani',
  'veg biryani': 'Biryani',
  'chocolate milkshake': 'Milkshake',
  'strawberry milkshake': 'Milkshake',
  'chocolate ice cream': 'Icecream',
  'chocolate falooda': 'Falooda',
  'masala dosa': 'Dosa',
  'plain dosa': 'Dosa',
  'chicken noodles': 'Noodles',
  'veg noodles': 'Noodles',
  'chicken burger': 'Burger',
  'cheese pizza': 'Pizza',
  'tandoori chicken': 'Tandoori',
  'ghee roast': 'Roast',
  'ghee roast chicken': 'Roast',
  'vegetable biryani': 'Biryani',
  'paneer biryani': 'Biryani',
  'prawn biryani': 'Biryani',
  'fish biryani': 'Biryani',
  'ambur biryani': 'Biryani',
  'dindigul biryani': 'Biryani',
  'lucknowi biryani': 'Biryani',
  'awadhi biryani': 'Biryani',
  'kolkata biryani': 'Biryani',
  'malabar biryani': 'Biryani',
  'thalassery biryani': 'Biryani',
  'pot biryani': 'Biryani',
  'handi biryani': 'Biryani',
  'fry piece biryani': 'Biryani',
  'boneless biryani': 'Biryani',
  'family pack biryani': 'Biryani',
  'mini biryani': 'Biryani',
  // Chicken / Mutton / Tandoori
  'tandoori chicken half': 'Tandoori',
  'tandoori chicken full': 'Tandoori',
  'tandoori chicken tikka': 'Tandoori',
  'tandoori wings': 'Tandoori',
  'peri peri chicken': 'Chicken',
  'crispy fried chicken': 'Fried Chicken',
  'honey chilli chicken': 'Chicken',
  'chilli chicken': 'Chicken',
  'pepper chicken': 'Chicken',
  'chicken 65': 'Chicken 65',
  'dragon chicken': 'Chicken',
  'chicken tikka': 'Chicken Tikka',
  'chicken tikka masala': 'Tikka Masala',
  'butter chicken': 'Butter Chicken',
  'chicken curry': 'Curry',
  'chicken gravy': 'Curry',
  'chicken lollipop': 'Lollipop',
  'chicken manchurian': 'Manchurian',
  'kadai chicken': 'Chicken',
  'murgh makhani': 'Butter Chicken',
  'mutton curry': 'Mutton Curry',
  'mutton rogan josh': 'Rogan Josh',
  'mutton keema': 'Keema',
  'mutton chukka': 'Mutton',
  'mutton pepper fry': 'Mutton',
  'mutton fry': 'Mutton',
  'rogan josh': 'Rogan Josh',
  'nalli nihari': 'Nihari',
  'nihari': 'Nihari',
  'keema pav': 'Keema',
  // Dosa
  'ghee roast dosa': 'Dosa',
  'onion dosa': 'Dosa',
  'rava dosa': 'Dosa',
  'mysore dosa': 'Dosa',
  'mysore masala dosa': 'Dosa',
  'paper dosa': 'Dosa',
  'necho dosa': 'Dosa',
  'set dosa': 'Dosa',
  'podi dosa': 'Dosa',
  'cheese dosa': 'Dosa',
  'crispy dosa': 'Dosa',
  'special dosa': 'Dosa',
  // Idli
  'mini idli': 'Idli',
  'sambar idli': 'Idli',
  'idli sambar': 'Idli',
  'idli vada combo': 'Idli Vada',
  'idli podi': 'Idli',
  'soft idli': 'Idli',
  'steamed idli': 'Idli',
  'button idli': 'Idli',
  'ragi idli': 'Idli',
  // Pongal
  'ven pongal': 'Pongal',
  'sweet pongal': 'Pongal',
  'pongal sambar': 'Pongal',
  'khara pongal': 'Pongal',
  'ghee pongal': 'Pongal',
  'pongal vada combo': 'Pongal',
  'chakkara pongal': 'Pongal',
  // Parotta
  'plain parotta': 'Parotta',
  'kothu parotta': 'Parotta',
  'kothu parota': 'Parotta',
  'parotta salna': 'Parotta',
  'egg parotta': 'Parotta',
  'chicken kothu parotta': 'Parotta',
  'mutton kothu parotta': 'Parotta',
  'vella parotta': 'Parotta',
  'wheat parotta': 'Parotta',
  'barotta': 'Parotta',
  // Rice / Fried Rice
  'chicken fried rice': 'Fried Rice',
  'schezwan fried rice': 'Fried Rice',
  'veg fried rice': 'Fried Rice',
  'vegetable fried rice': 'Fried Rice',
  'egg fried rice': 'Fried Rice',
  'paneer fried rice': 'Fried Rice',
  'jeera rice': 'Jeera Rice',
  'veg pulao': 'Pulao',
  'chicken pulao': 'Pulao',
  'veg pulav': 'Pulao',
  'ghee rice': 'Ghee Rice',
  'curd rice': 'Curd Rice',
  'lemon rice': 'Lemon Rice',
  'tamarind rice': 'Tamarind Rice',
  'coconut rice': 'Coconut Rice',
  'tomato rice': 'Tomato Rice',
  'rasam rice': 'Rasam Rice',
  'bisibele bath': 'Bisibele Bath',
  'sambar rice': 'Sambar Rice',
  'veg meals': 'Meals',
  'south indian meals': 'Meals',
  'mini meals': 'Meals',
  'thali meals': 'Meals',
  'banana leaf meals': 'Meals',
  'full meals': 'Meals',
  'non veg meals': 'Meals',
  'chicken meals': 'Meals',
  // Noodles
  'vegetable noodles': 'Noodles',
  'hakka noodles': 'Noodles',
  'schezwan noodles': 'Noodles',
  'egg noodles': 'Noodles',
  'paneer noodles': 'Noodles',
  'maggi noodles': 'Noodles',
  // Pizza
  'margherita pizza': 'Pizza',
  'farmhouse pizza': 'Pizza',
  'veg pizza': 'Pizza',
  'chicken pizza': 'Pizza',
  'pepperoni pizza': 'Pizza',
  'bbq chicken pizza': 'Pizza',
  'paneer pizza': 'Pizza',
  'corn pizza': 'Pizza',
  // Burger
  'veg burger': 'Burger',
  'cheese burger': 'Burger',
  'double patty burger': 'Burger',
  'paneer burger': 'Burger',
  'aloo tikki burger': 'Burger',
  'zinger burger': 'Burger',
  // Sandwich
  'veg sandwich': 'Sandwich',
  'chicken sandwich': 'Sandwich',
  'grilled sandwich': 'Sandwich',
  'club sandwich': 'Sandwich',
  'cheese sandwich': 'Sandwich',
  'bombay sandwich': 'Sandwich',
  'masala sandwich': 'Sandwich',
  // Shawarma
  'chicken shawarma': 'Shawarma',
  'veg shawarma': 'Shawarma',
  'shawarma roll': 'Shawarma',
  'mutton shawarma': 'Shawarma',
  'arabian shawarma': 'Shawarma',
  // Sweets
  'gulab jamun': 'Gulab Jamun',
  'kesari': 'Kesari',
  'palkova': 'Palkova',
  'mysore pak': 'Mysore Pak',
  'laddu': 'Laddu',
  'mysore pak special': 'Mysore Pak',
  'jalebi': 'Jalebi',
  'rava kesari': 'Kesari',
  'jangiri': 'Jangiri',
  'boondi laddu': 'Laddu',
  // Ice Cream
  'vanilla ice cream': 'Ice Cream',
  'mango ice cream': 'Ice Cream',
  'butterscotch ice cream': 'Ice Cream',
  'strawberry ice cream': 'Ice Cream',
  'kesar pista ice cream': 'Ice Cream',
  'sitaphal ice cream': 'Ice Cream',
  'dry fruit ice cream': 'Ice Cream',
  // Juices & drinks
  'mango juice': 'Mango Juice',
  'watermelon juice': 'Watermelon Juice',
  'fresh lime juice': 'Lime Juice',
  'sweet lime juice': 'Lime Juice',
  'orange juice': 'Orange Juice',
  'pineapple juice': 'Pineapple Juice',
  'mixed fruit juice': 'Fruit Juice',
  'grape juice': 'Grape Juice',
  'badam milk': 'Badam Milk',
  'rose milk': 'Rose Milk',
  'filter coffee': 'Filter Coffee',
  'masala chai': 'Masala Chai',
  // Desserts
  'chocolate brownie': 'Brownie',
  'gulab jamun with ice cream': 'Gulab Jamun',
  'rasmalai': 'Rasmalai',
  'kheer': 'Kheer',
  'payasam': 'Payasam',
  'carrot halwa': 'Halwa',
  'badam kheer': 'Kheer',
  'chocolate lava cake': 'Lava Cake',
  'tiramisu': 'Tiramisu',
  'fruit custard': 'Custard',
};

/// Canonical dish keywords (display form) mapped to their token list.
/// Longer / multi-word keywords are preferred so "Fried Rice" wins over
/// "Rice" and "Chicken".
const List<MapEntry<String, String>> _canonicalKeywords = [
  MapEntry('fried rice', 'Fried Rice'),
  MapEntry('ice cream', 'Ice Cream'),
  MapEntry('butter chicken', 'Butter Chicken'),
  MapEntry('chicken tikka', 'Chicken Tikka'),
  MapEntry('chicken 65', 'Chicken 65'),
  MapEntry('tikka masala', 'Tikka Masala'),
  MapEntry('rogan josh', 'Rogan Josh'),
  MapEntry('ghee rice', 'Ghee Rice'),
  MapEntry('jeera rice', 'Jeera Rice'),
  MapEntry('curd rice', 'Curd Rice'),
  MapEntry('lemon rice', 'Lemon Rice'),
  MapEntry('gulab jamun', 'Gulab Jamun'),
  MapEntry('mysore pak', 'Mysore Pak'),
  MapEntry('badam milk', 'Badam Milk'),
  MapEntry('rose milk', 'Rose Milk'),
  MapEntry('filter coffee', 'Filter Coffee'),
  MapEntry('masala chai', 'Masala Chai'),
  MapEntry('lava cake', 'Lava Cake'),
  MapEntry('bisibele bath', 'Bisibele Bath'),
  MapEntry('biryani', 'Biryani'),
  MapEntry('shawarma', 'Shawarma'),
  MapEntry('tandoori', 'Tandoori'),
  MapEntry('manchurian', 'Manchurian'),
  MapEntry('lollipop', 'Lollipop'),
  MapEntry('pulao', 'Pulao'),
  MapEntry('pulav', 'Pulao'),
  MapEntry('noodles', 'Noodles'),
  MapEntry('parotta', 'Parotta'),
  MapEntry('parota', 'Parotta'),
  MapEntry('pongal', 'Pongal'),
  MapEntry('dosa', 'Dosa'),
  MapEntry('idli', 'Idli'),
  MapEntry('pizza', 'Pizza'),
  MapEntry('burger', 'Burger'),
  MapEntry('sandwich', 'Sandwich'),
  MapEntry('meals', 'Meals'),
  MapEntry('thali', 'Meals'),
  MapEntry('keema', 'Keema'),
  MapEntry('nihari', 'Nihari'),
  MapEntry('payasam', 'Payasam'),
  MapEntry('kheer', 'Kheer'),
  MapEntry('rasmalai', 'Rasmalai'),
  MapEntry('tiramisu', 'Tiramisu'),
  MapEntry('custard', 'Custard'),
  MapEntry('halwa', 'Halwa'),
  MapEntry('kesari', 'Kesari'),
  MapEntry('jalebi', 'Jalebi'),
  MapEntry('jangiri', 'Jangiri'),
  MapEntry('laddu', 'Laddu'),
  MapEntry('palkova', 'Palkova'),
  MapEntry('milkshake', 'Milkshake'),
  MapEntry('falooda', 'Falooda'),
  MapEntry('roast', 'Roast'),
  MapEntry('fried chicken', 'Fried Chicken'),
  MapEntry('chicken', 'Chicken'),
  MapEntry('mutton', 'Mutton'),
  MapEntry('prawn', 'Prawn'),
  MapEntry('paneer', 'Paneer'),
  MapEntry('egg', 'Egg'),
  MapEntry('rice', 'Rice'),
];

/// Canonical keywords sorted longest-first so multi-word matches win.
final List<MapEntry<String, String>> _rankedKeywords = () {
  final sorted = List<MapEntry<String, String>>.of(_canonicalKeywords)
    ..sort((a, b) => b.key.length.compareTo(a.key.length));
  return sorted;
}();

String _titleCaseFallback(String normalized) {
  final words = normalized.split(' ').where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '';
  final word = words.last;
  return word[0].toUpperCase() + word.substring(1);
}

/// Short recognisable display name for a long catalogue dish name.
/// Falls back to at most two words when nothing matches.
String shortDishName(String raw) {
  final normalized = normalizeDishName(raw);
  if (normalized.isEmpty) return raw.trim();

  final exact = dishShortNames[normalized];
  if (exact != null) return exact;

  final padded = ' $normalized ';
  for (final entry in _rankedKeywords) {
    if (padded.contains(' ${entry.key} ')) return entry.value;
  }

  return _titleCaseFallback(normalized);
}
