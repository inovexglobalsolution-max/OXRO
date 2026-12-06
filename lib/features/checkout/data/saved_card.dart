import 'package:oxro/features/checkout/data/card_network.dart';

class SavedCard {
  const SavedCard({
    required this.id,
    required this.network,
    required this.last4,
    required this.cardType,
    this.tokenId,
    this.userId,
    this.cardHolderName = '',
    this.expiryMonth = 1,
    this.expiryYear = 2030,
    this.paymentToken,
    this.isDefault = false,
  });

  final String id;
  final CardNetwork network;
  final String last4;
  final String cardType; // e.g. 'Debit Card' / 'Credit Card'
  final String? tokenId;
  final String? userId;
  final String cardHolderName;
  final int expiryMonth;
  final int expiryYear;
  final String? paymentToken;
  final bool isDefault;

  String get maskedNumber => '\u2022\u2022\u2022\u2022 $last4';
  String get displayLabel => '${network.label} $maskedNumber';
  String get type =>
      cardType.toLowerCase().contains('debit') ? 'debit_card' : 'credit_card';
  String get cardBrand => network.name;
  String get brand => network.name;
  String get expiryLabel =>
      '${expiryMonth.toString().padLeft(2, '0')}/${(expiryYear % 100).toString().padLeft(2, '0')}';

  SavedCard copyWith({bool? isDefault}) => SavedCard(
    id: id,
    network: network,
    last4: last4,
    cardType: cardType,
    tokenId: tokenId,
    userId: userId,
    cardHolderName: cardHolderName,
    expiryMonth: expiryMonth,
    expiryYear: expiryYear,
    paymentToken: paymentToken,
    isDefault: isDefault ?? this.isDefault,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'network': network.name,
    'cardBrand': network.name,
    'last4': last4,
    'cardLastFour': last4,
    'cardType': cardType,
    'type': type,
    'cardHolderName': cardHolderName,
    'expiryMonth': expiryMonth,
    'expiryYear': expiryYear,
    'paymentToken': paymentToken ?? tokenId,
    'tokenId': tokenId ?? paymentToken,
    'isDefault': isDefault,
  };

  static SavedCard fromJson(Map<String, dynamic> j) {
    final networkName =
        (j['network'] as String?) ??
        (j['cardBrand'] as String?) ??
        (j['brand'] as String?) ??
        'unknown';
    final network = CardNetwork.values.firstWhere(
      (n) => n.name == networkName.toLowerCase(),
      orElse: () => CardNetwork.unknown,
    );
    final last4 =
        ((j['last4'] as String?) ?? (j['cardLastFour'] as String?) ?? '')
            .trim();
    final rawType =
        (j['cardType'] as String?) ?? (j['type'] as String?) ?? 'Card';
    final cardType = rawType == 'debit_card'
        ? 'Debit Card'
        : rawType == 'credit_card'
        ? 'Credit Card'
        : rawType.trim();
    return SavedCard(
      id: (j['id'] as String? ?? '').trim(),
      userId: (j['userId'] as String?)?.trim(),
      tokenId:
          (j['tokenId'] as String?)?.trim() ??
          (j['paymentToken'] as String?)?.trim(),
      paymentToken:
          (j['paymentToken'] as String?)?.trim() ??
          (j['tokenId'] as String?)?.trim(),
      network: network,
      last4: last4,
      cardType: cardType.isEmpty ? 'Card' : cardType,
      cardHolderName:
          ((j['cardHolderName'] as String?) ??
                  (j['holderName'] as String?) ??
                  '')
              .trim(),
      expiryMonth: (j['expiryMonth'] as num?)?.toInt() ?? 1,
      expiryYear: (j['expiryYear'] as num?)?.toInt() ?? 2030,
      isDefault: j['isDefault'] == true,
    );
  }
}
