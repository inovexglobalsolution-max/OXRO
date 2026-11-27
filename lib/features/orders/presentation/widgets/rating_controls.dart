import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';

/// Reusable 1–5 star input. [keyPrefix] becomes ValueKey('${prefix}_$i').
class StarRow extends StatelessWidget {
  const StarRow({
    super.key,
    required this.keyPrefix,
    required this.value,
    required this.onChanged,
    this.size = 34,
    this.color = OxroColors.primary,
  });

  final String keyPrefix;
  final int value;
  final ValueChanged<int> onChanged;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            key: ValueKey('${keyPrefix}_$i'),
            onTap: () => onChanged(i),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_border_rounded,
                size: size,
                color: color,
              ),
            ),
          ),
      ],
    );
  }
}

/// Selectable feedback chips (one or many).
class TagChips extends StatelessWidget {
  const TagChips({
    super.key,
    required this.keyPrefix,
    required this.labels,
    required this.selected,
    required this.onToggle,
  });

  final String keyPrefix;
  final List<String> labels;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  static String slug(String label) => label
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'(^_|_$)'), '');

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in labels)
          GestureDetector(
            key: ValueKey('${keyPrefix}_${slug(label)}'),
            onTap: () => onToggle(label),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected.contains(label)
                    ? OxroColors.primary
                    : OxroColors.pageBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected.contains(label)
                      ? OxroColors.primary
                      : OxroColors.border,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected.contains(label)
                      ? Colors.white
                      : OxroColors.charcoal,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
