import 'package:oxro/app/theme/app_colors.dart';
import 'package:flutter/material.dart';

void showOxroSnack(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 2),
  SnackBarAction? action,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (message.isEmpty) return;
  final sm = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final resolvedAction =
      action ??
      ((actionLabel != null && actionLabel.isNotEmpty && onAction != null)
          ? SnackBarAction(
              label: actionLabel,
              textColor: Colors.white,
              onPressed: onAction,
            )
          : null);
  sm.showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: OxroColors.dark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      duration: duration,
      action: resolvedAction,
    ),
  );
}
