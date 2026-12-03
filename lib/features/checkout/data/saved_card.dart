import 'package:oxro/features/checkout/data/card_network.dart';

class SavedCard {
  const SavedCard({
    required this.id,
    required this.network,
    required this.last4,
    required this.cardType,
    this.tokenId,
  });

  final String id;
  final CardNetwork network;
  final String last4;
  final String cardType; // e.g. 'Debit Card' / 'Credit Card'
  final String? tokenId;

  String get maskedNumber => '•••• $last4';
  String get displayLabel => '${network.label} $maskedNumber';

  Map<String, dynamic> toJson() => {
    'id': id,
    'network': network.name,
    'last4': last4,
    'cardType': cardType,
  };

  static SavedCard fromJson(Map<String, dynamic> j) {
    final networkName = j['network'] as String? ?? 'unknown';
    final network = CardNetwork.values.firstWhere(
      (n) => n.name == networkName,
      orElse: () => CardNetwork.unknown,
    );
    final last4 = (j['last4'] as String? ?? '').trim();
    return SavedCard(
      id: (j['id'] as String? ?? '').trim(),
      tokenId: (j['tokenId'] as String?)?.trim(),
      network: network,
      last4: last4,
      cardType: (j['cardType'] as String? ?? 'Card').trim(),
    );
  }
}
