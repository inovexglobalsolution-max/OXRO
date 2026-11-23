import 'package:flutter/material.dart';

/// App-wide route observer so screens can react to being
/// covered/uncovered by pushed routes (e.g. reset Home scroll on return).
final routeObserver = RouteObserver<PageRoute<dynamic>>();
