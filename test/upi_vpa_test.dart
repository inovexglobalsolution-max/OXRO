import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/checkout/data/gateway_config.dart';
import 'package:oxro/features/checkout/data/upi_intent.dart';

void main() {
  test('gateway config falls back to the OXRO merchant VPA', () async {
    GatewayConfigStore.instance.resetForTests();
    addTearDown(GatewayConfigStore.instance.resetForTests);

    final config = await GatewayConfigStore.instance.load();
    expect(config.merchantVpa, '6383737008@hdfc');

    final uri = buildUpiPayUri(
      merchantVpa: config.merchantVpa,
      merchantName: config.merchantName,
      amountPaise: 80600,
      transactionRef: 'oxro_test',
      transactionNote: 'test',
    );
    expect(uri.queryParameters['pa'], '6383737008@hdfc');
    expect(uri.queryParameters['am'], '806.00');
  });
}
