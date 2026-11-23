import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/help/data/support_store.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';

/// Bottom-of-menu footer: sustainability banner, legal/menu notes, a report
/// action and the restaurant's FSSAI details.
class RestaurantFooter extends StatelessWidget {
  const RestaurantFooter({super.key, required this.restaurant});

  final Restaurant restaurant;

  static const _infoPoints = [
    'Menu items, nutritional information and prices are set directly by the restaurant.',
    'Nutritional information values displayed are indicative per serving and may vary depending on the ingredients, portion size and customizations.',
    'An average active adult requires 2,000 kcal energy per day; however, calorie needs may vary.',
    'Additional taxes and charges, including platform fee, delivery and packaging charges, may be applicable at checkout.',
    'Packaging charges are decided and charged by the restaurant.',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: OxroColors.pageBg,
        border: Border(top: BorderSide(color: OxroColors.border)),
      ),
      padding: EdgeInsets.fromLTRB(context.padX, 18, context.padX, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SustainabilityBanner(),
          const SizedBox(height: 18),
          for (final point in _infoPoints) ...[
            _InfoPoint(text: point),
            if (point != _infoPoints.last) const SizedBox(height: 9),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: OxroColors.border),
          const SizedBox(height: 6),
          _ReportIssueRow(
            onTap: () => _showMenuReportSheet(context, restaurant),
          ),
          const SizedBox(height: 16),
          _FssaiBlock(license: restaurant.fssaiLicense),
        ],
      ),
    );
  }
}

class _SustainabilityBanner extends StatelessWidget {
  const _SustainabilityBanner();

  static const _mintDeep = Color(0xFF0F5A3C);

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('restaurant_sustainability_banner'),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF9F1), Color(0xFFD2F1E3)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBDE7D4)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 330;
          final artW = compact ? 88.0 : 108.0;
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'Delivering for People and Planet',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: _mintDeep,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Every order, a little greener',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF3D7A5F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                label: 'Two delivery partners on scooters',
                child: SizedBox(
                  width: artW,
                  height: 64,
                  child: CustomPaint(painter: const _DeliveryRidersPainter()),
                ),
              ),
              const SizedBox(width: 2),
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: _mintDeep,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoPoint extends StatelessWidget {
  const _InfoPoint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 5),
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: OxroColors.muted,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: OxroColors.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportIssueRow extends StatelessWidget {
  const _ReportIssueRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('restaurant_report_issue'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.report_problem_outlined,
                size: 17,
                color: OxroColors.coral,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Report an issue with the menu',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: OxroColors.coral,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: OxroColors.coral,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FssaiBlock extends StatelessWidget {
  const _FssaiBlock({required this.license});

  final String license;

  @override
  Widget build(BuildContext context) {
    final hasLicense = license.trim().isNotEmpty;
    return Row(
      key: const ValueKey('restaurant_fssai'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0xFF9AD6B8)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.verified_rounded, size: 13, color: Color(0xFF1F8A5B)),
              Text(
                'FSSAI',
                style: TextStyle(
                  fontSize: 7,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                  color: Color(0xFF1F8A5B),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'FSSAI License',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: OxroColors.charcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hasLicense
                    ? 'Lic. No. ${license.trim()}'
                    : 'License details unavailable',
                style: const TextStyle(
                  fontSize: 10.5,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                  color: OxroColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuIssue {
  const _MenuIssue(this.id, this.label, this.icon, {this.requiresNote = false});

  final String id;
  final String label;
  final IconData icon;
  final bool requiresNote;
}

const _menuIssues = [
  _MenuIssue('menu_price', 'Incorrect price', Icons.currency_rupee_rounded),
  _MenuIssue(
    'menu_info',
    'Incorrect or missing information',
    Icons.info_outline_rounded,
  ),
  _MenuIssue(
    'menu_availability',
    'Item not available',
    Icons.remove_shopping_cart_outlined,
  ),
  _MenuIssue('menu_veg', 'Wrong veg / non-veg label', Icons.eco_outlined),
  _MenuIssue(
    'menu_quality',
    'Hygiene or quality concern',
    Icons.health_and_safety_outlined,
  ),
  _MenuIssue(
    'menu_other',
    'Other',
    Icons.more_horiz_rounded,
    requiresNote: true,
  ),
];

Future<void> _showMenuReportSheet(
  BuildContext context,
  Restaurant restaurant,
) async {
  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _MenuReportSheet(restaurant: restaurant),
  );
  if (submitted == true && context.mounted) {
    showOxroSnack(context, 'Thanks! Your menu report was submitted');
  }
}

class _MenuReportSheet extends StatefulWidget {
  const _MenuReportSheet({required this.restaurant});

  final Restaurant restaurant;

  @override
  State<_MenuReportSheet> createState() => _MenuReportSheetState();
}

class _MenuReportSheetState extends State<_MenuReportSheet> {
  final _note = TextEditingController();
  _MenuIssue? _selected;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    final selected = _selected;
    if (selected == null) return false;
    if (selected.requiresNote && _note.text.trim().isEmpty) return false;
    return true;
  }

  void _submit() {
    final selected = _selected;
    if (!_canSubmit || selected == null) return;
    SupportStore.instance.submit(
      source: SupportSource.bag,
      categoryId: selected.id,
      categoryLabel: selected.label,
      restaurantName: widget.restaurant.name,
      note: _note.text,
    );
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: OxroColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Report an issue with the menu',
                  key: ValueKey('menu_report_sheet'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: OxroColors.charcoal,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.restaurant.name} · Help us keep this menu accurate',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: OxroColors.muted,
                  ),
                ),
                const SizedBox(height: 14),
                for (final issue in _menuIssues) ...[
                  _IssueTile(
                    issue: issue,
                    selected: _selected?.id == issue.id,
                    onTap: () => setState(() => _selected = issue),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 2),
                TextField(
                  key: const ValueKey('menu_report_note'),
                  controller: _note,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 300,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(
                    fontSize: 13,
                    color: OxroColors.charcoal,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Add details (optional)',
                    hintStyle: const TextStyle(
                      fontSize: 12.5,
                      color: OxroColors.muted,
                    ),
                    filled: true,
                    fillColor: OxroColors.pageBg,
                    counterText: '',
                    contentPadding: const EdgeInsets.all(12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: OxroColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: OxroColors.coral),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('menu_report_submit'),
                    onPressed: _canSubmit ? _submit : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: OxroColors.coral,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: OxroColors.border,
                      disabledForegroundColor: OxroColors.muted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('Submit report'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({
    required this.issue,
    required this.selected,
    required this.onTap,
  });

  final _MenuIssue issue;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('menu_report_category_${issue.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? OxroColors.coral.withValues(alpha: 0.07)
                : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? OxroColors.coral : OxroColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                issue.icon,
                size: 18,
                color: selected ? OxroColors.coral : OxroColors.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  issue.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? OxroColors.charcoal
                        : OxroColors.charcoal.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: selected ? OxroColors.coral : OxroColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stylised illustration: two delivery partners riding scooters.
class _DeliveryRidersPainter extends CustomPainter {
  const _DeliveryRidersPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 120;
    final shadow = Paint()..color = const Color(0x1F0F5A3C);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.52, size.height * 0.94),
        width: size.width * 0.94,
        height: size.height * 0.1,
      ),
      shadow,
    );

    _scooter(
      canvas,
      Offset(size.width * 0.22, size.height * 0.6),
      scale * 0.82,
    );
    _scooter(canvas, Offset(size.width * 0.66, size.height * 0.8), scale);
  }

  void _scooter(Canvas canvas, Offset base, double s) {
    final wheel = Paint()..color = const Color(0xFF15543D);
    final hub = Paint()..color = const Color(0xFF8FD6B7);
    final body = Paint()..color = Colors.white;
    final accent = Paint()..color = const Color(0xFF2E9E6B);
    final skin = Paint()..color = const Color(0xFFE8B98F);
    final shirt = Paint()..color = const Color(0xFF1F8A5B);
    final helmet = Paint()..color = const Color(0xFF0F5A3C);
    final box = Paint()..color = const Color(0xFFFF9A4D);
    final light = Paint()..color = const Color(0xFFFFC94D);
    final motion = Paint()
      ..color = const Color(0x332E9E6B)
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round;

    final rear = Offset(base.dx, base.dy);
    final front = Offset(base.dx + 34 * s, base.dy);

    for (var i = 0; i < 3; i++) {
      final y = base.dy - (4 + i * 4) * s;
      canvas.drawLine(
        Offset(base.dx - (16 + i * 3) * s, y),
        Offset(base.dx - (7 + i) * s, y),
        motion,
      );
    }

    canvas.drawCircle(rear, 7 * s, wheel);
    canvas.drawCircle(front, 7 * s, wheel);
    canvas.drawCircle(rear, 2.6 * s, hub);
    canvas.drawCircle(front, 2.6 * s, hub);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rear.dx - 2 * s,
          base.dy - 10 * s,
          front.dx + 2 * s,
          base.dy - 4 * s,
        ),
        Radius.circular(4 * s),
      ),
      body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rear.dx - 1 * s,
          base.dy - 24 * s,
          rear.dx + 14 * s,
          base.dy - 8 * s,
        ),
        Radius.circular(6 * s),
      ),
      body,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          front.dx - 8 * s,
          base.dy - 30 * s,
          front.dx + 3 * s,
          base.dy - 8 * s,
        ),
        Radius.circular(6 * s),
      ),
      body,
    );
    canvas.drawCircle(
      Offset(front.dx - 1 * s, base.dy - 24 * s),
      2.6 * s,
      light,
    );

    final handle = Paint()
      ..color = const Color(0xFF15543D)
      ..strokeWidth = 2.4 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(front.dx - 6 * s, base.dy - 30 * s),
      Offset(front.dx - 14 * s, base.dy - 34 * s),
      handle,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rear.dx + 6 * s,
          base.dy - 27 * s,
          rear.dx + 22 * s,
          base.dy - 22 * s,
        ),
        Radius.circular(3 * s),
      ),
      accent,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rear.dx - 6 * s,
          base.dy - 40 * s,
          rear.dx + 8 * s,
          base.dy - 25 * s,
        ),
        Radius.circular(3 * s),
      ),
      box,
    );
    final lid = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.4 * s;
    canvas.drawLine(
      Offset(rear.dx - 4 * s, base.dy - 35 * s),
      Offset(rear.dx + 6 * s, base.dy - 35 * s),
      lid,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rear.dx + 12 * s,
          base.dy - 24 * s,
          rear.dx + 20 * s,
          base.dy - 10 * s,
        ),
        Radius.circular(3 * s),
      ),
      Paint()..color = const Color(0xFF243B33),
    );

    final torso = Path()
      ..moveTo(rear.dx + 12 * s, base.dy - 24 * s)
      ..lineTo(rear.dx + 24 * s, base.dy - 40 * s)
      ..lineTo(rear.dx + 34 * s, base.dy - 34 * s)
      ..lineTo(rear.dx + 22 * s, base.dy - 20 * s)
      ..close();
    canvas.drawPath(torso, shirt);

    final arm = Paint()
      ..color = shirt.color
      ..strokeWidth = 3 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rear.dx + 26 * s, base.dy - 35 * s),
      Offset(front.dx - 14 * s, base.dy - 33 * s),
      arm,
    );
    canvas.drawCircle(
      Offset(front.dx - 14 * s, base.dy - 33 * s),
      1.8 * s,
      skin,
    );

    final head = Offset(rear.dx + 29 * s, base.dy - 44 * s);
    canvas.drawCircle(head, 5.2 * s, skin);
    final helmetPath = Path()
      ..addArc(Rect.fromCircle(center: head, radius: 6 * s), 3.14159, 3.14159);
    canvas.drawPath(helmetPath, helmet);
    canvas.drawCircle(
      Offset(head.dx + 2.6 * s, head.dy + 0.6 * s),
      1.1 * s,
      Paint()..color = const Color(0xFF0B2B1F),
    );
  }

  @override
  bool shouldRepaint(covariant _DeliveryRidersPainter oldDelegate) => false;
}
