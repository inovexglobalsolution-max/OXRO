enum CardNetwork { visa, mastercard, rupay, unknown }

extension CardNetworkX on CardNetwork {
  String get label => switch (this) {
    CardNetwork.visa => 'Visa',
    CardNetwork.mastercard => 'Mastercard',
    CardNetwork.rupay => 'RuPay',
    CardNetwork.unknown => 'Card',
  };

  String get asset => switch (this) {
    CardNetwork.visa => 'assets/images/payment_methods/visa.svg',
    CardNetwork.mastercard => 'assets/images/payment_methods/mastercard.svg',
    CardNetwork.rupay => '',
    CardNetwork.unknown => '',
  };
}

class CardNetworkDetector {
  CardNetworkDetector._();

  static String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

  /// Detects network from raw card digits. Returns [CardNetwork.unknown] until
  /// enough prefix digits are present to avoid showing an incorrect network.
  static CardNetwork detect(String input) {
    final d = digitsOnly(input);
    if (d.length < 4) return CardNetwork.unknown;
    if (d.startsWith('4')) return CardNetwork.visa;
    final p2 = int.tryParse(d.substring(0, 2)) ?? -1;
    final p4 = int.tryParse(d.substring(0, 4)) ?? -1;
    if ((p2 >= 51 && p2 <= 55) || (p4 >= 2221 && p4 <= 2720)) {
      return CardNetwork.mastercard;
    }
    if (p2 == 60 ||
        p2 == 65 ||
        p2 == 81 ||
        p2 == 82 ||
        p4 == 5085 ||
        p4 == 5086 ||
        p4 == 5087 ||
        p4 == 5088 ||
        p4 == 5089) {
      return CardNetwork.rupay;
    }
    if (p4 >= 3538 && p4 <= 3589) return CardNetwork.rupay;
    return CardNetwork.unknown;
  }

  static bool isValidLength(CardNetwork network, String digits) {
    final len = digits.length;
    return switch (network) {
      CardNetwork.visa => len == 13 || len == 16 || len == 19,
      CardNetwork.mastercard => len == 16,
      CardNetwork.rupay => len == 16 || len == 19,
      CardNetwork.unknown => len >= 13 && len <= 19,
    };
  }

  static bool luhnValid(String input) {
    final d = digitsOnly(input);
    if (d.length < 12) return false;
    var sum = 0;
    var alt = false;
    for (var i = d.length - 1; i >= 0; i--) {
      var n = int.parse(d[i]);
      if (alt) {
        n *= 2;
        if (n > 9) n -= 9;
      }
      sum += n;
      alt = !alt;
    }
    return sum % 10 == 0;
  }

  static bool isExpired(String mmYY, DateTime now) {
    final p = parseExpiry(mmYY);
    if (p == null) return true;
    final year = p.$2;
    final month = p.$1;
    // Valid through end of expiry month.
    return year < now.year || (year == now.year && month < now.month);
  }

  /// Returns (month, fullYear) or null.
  static (int, int)? parseExpiry(String mmYY) {
    final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(mmYY.trim());
    if (m == null) return null;
    final month = int.tryParse(m.group(1)!);
    final yy = int.tryParse(m.group(2)!);
    if (month == null || yy == null || month < 1 || month > 12) return null;
    return (month, 2000 + yy);
  }

  static bool cvvValid(String cvv, CardNetwork network) {
    final d = digitsOnly(cvv);
    return switch (network) {
      CardNetwork.unknown => d.length == 3 || d.length == 4,
      _ => d.length == 3,
    };
  }
}
