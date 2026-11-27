import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Stitch "Animated Payment App Interface" brand tiles, shared by checkout
/// payment selection and the wallet top-up route sheet.
class PaymentBrandIcon extends StatelessWidget {
  const PaymentBrandIcon.gpay({Key? key}) : this._('gpay', null, key: key);
  const PaymentBrandIcon.phonepe({Key? key})
    : this._('phonepe', null, key: key);
  const PaymentBrandIcon.whatsapp({Key? key})
    : this._('whatsapp', null, key: key);
  const PaymentBrandIcon.paytm({Key? key}) : this._('paytm', null, key: key);
  const PaymentBrandIcon.upi({Key? key}) : this._('upi', null, key: key);
  const PaymentBrandIcon.card({Key? key}) : this._('card', null, key: key);
  const PaymentBrandIcon.oxoMoney({Key? key}) : this._('oxo', null, key: key);
  const PaymentBrandIcon.wallet({Key? key}) : this._('wallet', null, key: key);
  const PaymentBrandIcon.bank({Key? key}) : this._('bank', null, key: key);
  const PaymentBrandIcon.cod({Key? key}) : this._('cod', null, key: key);

  const PaymentBrandIcon.forAsset(String? asset, {Key? key})
    : this._('asset', asset, key: key);

  const PaymentBrandIcon._(this._kind, this._asset, {Key? key});

  final String _kind;
  final String? _asset;

  static const _border = Color(0xFFE2E8F0);
  static const _orange = Color(0xFFEA580C);
  static const _ink = Color(0xFF0F172A);

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _border),
    ),
    child: _content(_kind),
  );

  Widget _content(String kind) => switch (kind) {
    'gpay' => SizedBox(
      width: 34,
      height: 34,
      child: CustomPaint(painter: GoogleLogoPainter()),
    ),
    'phonepe' => Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xFF5F259F),
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: Text(
          'पे',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            fontFamilyFallback: <String>['NotoSansDevanagari'],
          ),
        ),
      ),
    ),
    'whatsapp' => Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 26),
    ),
    'paytm' => RichText(
      text: const TextSpan(
        children: [
          TextSpan(
            text: 'Pay',
            style: TextStyle(
              color: Color(0xFF002E6E),
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
          TextSpan(
            text: 'tm',
            style: TextStyle(
              color: Color(0xFF00BAF2),
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ],
      ),
    ),
    'upi' => const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'UPI',
          style: TextStyle(
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w900,
            fontSize: 14,
            color: _ink,
          ),
        ),
        Text(
          'ID',
          style: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.w700,
            color: _orange,
          ),
        ),
      ],
    ),
    'card' => SizedBox(
      width: 30,
      height: 18,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                color: Color(0xFFEB001B),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: 0,
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                color: Color(0xFFF79E1B),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    ),
    'oxo' => _badge('OXO', const Color(0xFFEA580C), 11),
    'wallet' => _badge('W', const Color(0xFFD97706), 14),
    'bank' => _badge('BANK', const Color(0xFF0F2C59), 8),
    'cod' => _badge('COD', const Color(0xFF059669), 10),
    _ => _assetIcon(_asset),
  };

  Widget _badge(String text, Color color, double fontSize) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: fontSize,
        letterSpacing: 0.4,
      ),
    ),
  );

  Widget _assetIcon(String? asset) {
    if (asset == null) {
      return const Icon(
        Icons.account_balance_wallet_rounded,
        size: 22,
        color: _ink,
      );
    }
    if (asset.contains('google_pay')) return const PaymentBrandIcon.gpay();
    if (asset.contains('phonepe')) return const PaymentBrandIcon.phonepe();
    if (asset.contains('whatsapp')) return const PaymentBrandIcon.whatsapp();
    if (asset.contains('paytm')) return const PaymentBrandIcon.paytm();
    if (asset.contains('upi')) return const PaymentBrandIcon.upi();
    if (asset.contains('visa') ||
        asset.contains('mastercard') ||
        asset.contains('card') ||
        asset.contains('applepay')) {
      return const PaymentBrandIcon.card();
    }
    if (asset.contains('oxo')) return const PaymentBrandIcon.oxoMoney();
    if (asset.contains('bank')) return const PaymentBrandIcon.bank();
    if (asset.contains('cod')) return const PaymentBrandIcon.cod();
    if (asset.contains('wallet')) return const PaymentBrandIcon.wallet();
    return asset.endsWith('.svg')
        ? SvgPicture.asset(
            asset,
            width: 34,
            height: 26,
            fit: BoxFit.contain,
            placeholderBuilder: (_) => const Icon(
              Icons.account_balance_wallet_rounded,
              size: 22,
              color: _ink,
            ),
          )
        : Image.asset(
            asset,
            width: 34,
            height: 26,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.account_balance_wallet_rounded,
              size: 22,
              color: _ink,
            ),
          );
  }
}

/// Four-colour Google "G" from the Stitch payment design.
class GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final circle = Rect.fromCircle(center: center, radius: r);
    final paint = Paint()..style = PaintingStyle.fill;

    // Four coloured quarters of the Google ring.
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(circle, -math.pi / 2, math.pi / 2, true, paint);
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(circle, math.pi, math.pi / 2, true, paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(circle, math.pi / 2, math.pi / 2, true, paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(circle, 0, math.pi / 2, true, paint);

    // Hollow middle.
    paint.color = Colors.white;
    canvas.drawCircle(center, r * 0.55, paint);

    // Blue crossbar that makes it a "G".
    final bar = (r * 0.22).clamp(2.0, 5.0).toDouble();
    paint.color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - bar / 2, r, bar),
      paint,
    );

    // Thin white gap above the crossbar opens the G.
    paint.color = Colors.white;
    final gap = Path()
      ..moveTo(center.dx, center.dy - bar / 2)
      ..lineTo(size.width, center.dy - bar / 2)
      ..lineTo(size.width, center.dy - bar)
      ..lineTo(center.dx, center.dy - bar)
      ..close();
    canvas.drawPath(gap, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
