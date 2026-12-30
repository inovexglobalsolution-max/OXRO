import 'dart:async';

import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';

/// App-wide pull-to-refresh wrapper.
///
/// Renders a Material [RefreshIndicator] with the OXRO brand color
/// (same as the Offers screen). Only vertical primary scrolls trigger
/// it — nested horizontal rails/chips/PageViews never do.
///
/// Overlapping pulls are deduped: while a refresh is in flight,
/// further pulls await the same Future instead of firing another
/// request (stores dedupe again at their own level).
///
/// Failures never clear screen data or navigate away — the previous
/// content stays visible and a gentle snack invites a retry pull.
class OxroPullToRefresh extends StatefulWidget {
  const OxroPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  /// Awaits the screen's fresh-data fetch.
  final Future<void> Function() onRefresh;

  /// The screen's primary (vertical) scrollable.
  final Widget child;

  @override
  State<OxroPullToRefresh> createState() => _OxroPullToRefreshState();
}

class _OxroPullToRefreshState extends State<OxroPullToRefresh> {
  Future<void>? _inFlight;

  Future<void> _run() {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = () async {
      try {
        await widget.onRefresh();
      } catch (_) {
        if (mounted && context.mounted) {
          showOxroSnack(
            context,
            'Couldn’t refresh. Showing saved data — pull to retry.',
          );
        }
      } finally {
        _inFlight = null;
      }
    }();
    _inFlight = future;
    return future;
  }

  bool _predicate(ScrollNotification notification) =>
      notification.depth == 0 && notification.metrics.axis == Axis.vertical;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: OxroColors.royalBlue,
      backgroundColor: Colors.white,
      displacement: 40,
      notificationPredicate: _predicate,
      onRefresh: _run,
      child: widget.child,
    );
  }
}

/// Wraps empty-state content in an always-scrollable column so
/// pull-to-refresh still works when there is nothing to scroll.
class OxroPullToRefreshEmpty extends StatelessWidget {
  const OxroPullToRefreshEmpty({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: child,
        ),
      ),
    );
  }
}
