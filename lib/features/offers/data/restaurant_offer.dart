/// One live offer published by a registered OXRO restaurant partner.
class RestaurantOffer {
  const RestaurantOffer({
    required this.id,
    required this.restaurantName,
    required this.title,
    this.restaurantId = '',
    this.description = '',
    this.discountLabel = '',
    this.discountPercent,
    this.discountAmount,
    this.imageUrl = '',
    this.terms = '',
    this.validFrom,
    this.validUntil,
    this.unread = false,
    this.createdAt,
  });

  final String id;
  final String restaurantId;
  final String restaurantName;
  final String title;
  final String description;
  final String discountLabel;
  final int? discountPercent;
  final int? discountAmount;
  final String imageUrl;
  final String terms;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final bool unread;
  final DateTime? createdAt;

  bool get hasDiscount => discountLabel.trim().isNotEmpty;

  String get validityLabel {
    final until = validUntil;
    if (until == null) return 'Limited period';
    return 'Valid till ${_date(until)}';
  }

  String get shortDescription => description.trim().isEmpty
      ? 'Fresh offer from $restaurantName'
      : description;

  RestaurantOffer copyWith({bool? unread}) => RestaurantOffer(
    id: id,
    restaurantId: restaurantId,
    restaurantName: restaurantName,
    title: title,
    description: description,
    discountLabel: discountLabel,
    discountPercent: discountPercent,
    discountAmount: discountAmount,
    imageUrl: imageUrl,
    terms: terms,
    validFrom: validFrom,
    validUntil: validUntil,
    unread: unread ?? this.unread,
    createdAt: createdAt,
  );

  factory RestaurantOffer.fromJson(Map<String, dynamic> json) {
    int? asInt(Object? v) => v is num ? v.toInt() : null;
    return RestaurantOffer(
      id: (json['id'] as String?) ?? '',
      restaurantId: (json['restaurantId'] as String?) ?? '',
      restaurantName: (json['restaurantName'] as String?) ?? 'OXRO Partner',
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      discountLabel: (json['discountLabel'] as String?) ?? '',
      discountPercent: asInt(json['discountPercent']),
      discountAmount: asInt(json['discountAmount']),
      imageUrl: (json['imageUrl'] as String?) ?? '',
      terms: (json['terms'] as String?) ?? '',
      validFrom: _parseDate(json['validFrom']),
      validUntil: _parseDate(json['validUntil']),
      unread: (json['unread'] as bool?) ?? false,
      createdAt: _parseDate(json['createdAt']),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static String _date(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
