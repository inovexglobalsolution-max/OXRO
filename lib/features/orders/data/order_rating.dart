/// One customer's ratings for a delivered order.
///
/// The delivery partner and the restaurant are rated from separate screens,
/// so both halves live in the same record and are merged on submit.
/// [restaurantStars] / [partnerStars] are 0 until that half is submitted.
class OrderRating {
  const OrderRating({
    required this.orderId,
    this.restaurantId,
    this.restaurantName = '',
    this.partnerId,
    this.partnerName = '',
    this.restaurantStars = 0,
    this.partnerStars = 0,
    this.restaurantTags = const [],
    this.partnerTags = const [],
    this.restaurantNote = '',
    this.partnerNote = '',
    this.dishStars = const {},
    this.photoPaths = const [],
    this.tipPaise = 0,
    this.tipUtr = '',
    this.tipStatus = '',
    this.ratedAt,
  });

  final String orderId;
  final String? restaurantId;
  final String restaurantName;
  final String? partnerId;
  final String partnerName;
  final int restaurantStars;
  final int partnerStars;
  final List<String> restaurantTags;
  final List<String> partnerTags;
  final String restaurantNote;
  final String partnerNote;
  final Map<int, int> dishStars;
  final List<String> photoPaths;
  final int tipPaise;
  final String tipUtr;
  final String tipStatus;
  final DateTime? ratedAt;

  bool get hasRestaurantRating => restaurantStars > 0;
  bool get hasPartnerRating => partnerStars > 0;

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'partnerId': partnerId,
    'partnerName': partnerName,
    'restaurantStars': restaurantStars,
    'partnerStars': partnerStars,
    'restaurantTags': restaurantTags,
    'partnerTags': partnerTags,
    'restaurantNote': restaurantNote,
    'partnerNote': partnerNote,
    'dishStars': dishStars.entries
        .map((e) => {'dishId': e.key, 'stars': e.value})
        .toList(),
    'photoPaths': photoPaths,
    'tipPaise': tipPaise,
    'tipUtr': tipUtr,
    'tipStatus': tipStatus,
    'ratedAt': ratedAt?.toIso8601String(),
  };

  factory OrderRating.fromJson(Map<String, dynamic> m) {
    final dishes = <int, int>{};
    for (final v
        in (m['dishStars'] is List ? m['dishStars'] as List : const [])) {
      if (v is! Map) continue;
      final id = (v['dishId'] as num?)?.toInt();
      final stars = (v['stars'] as num?)?.toInt();
      if (id != null && stars != null) dishes[id] = stars.clamp(0, 5);
    }
    return OrderRating(
      orderId: (m['orderId'] as String?) ?? '',
      restaurantId: m['restaurantId'] as String?,
      restaurantName: (m['restaurantName'] as String?) ?? '',
      partnerId: m['partnerId'] as String?,
      partnerName: (m['partnerName'] as String?) ?? '',
      restaurantStars: ((m['restaurantStars'] as num?)?.toInt() ?? 0).clamp(
        0,
        5,
      ),
      partnerStars: ((m['partnerStars'] as num?)?.toInt() ?? 0).clamp(0, 5),
      restaurantTags: [
        for (final v
            in (m['restaurantTags'] is List
                ? m['restaurantTags'] as List
                : const []))
          if (v is String) v,
      ],
      partnerTags: [
        for (final v
            in (m['partnerTags'] is List ? m['partnerTags'] as List : const []))
          if (v is String) v,
      ],
      restaurantNote: (m['restaurantNote'] as String?) ?? '',
      partnerNote: (m['partnerNote'] as String?) ?? '',
      dishStars: dishes,
      photoPaths: [
        for (final v
            in (m['photoPaths'] is List ? m['photoPaths'] as List : const []))
          if (v is String) v,
      ],
      tipPaise: (m['tipPaise'] as num?)?.toInt() ?? 0,
      tipUtr: (m['tipUtr'] as String?) ?? '',
      tipStatus: (m['tipStatus'] as String?) ?? '',
      ratedAt: m['ratedAt'] == null
          ? null
          : DateTime.tryParse(m['ratedAt'] as String),
    );
  }
}
