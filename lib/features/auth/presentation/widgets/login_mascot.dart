import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'mascot_meal.dart';

class LoginMascot extends StatefulWidget {
  const LoginMascot({
    required this.typing,
    required this.meal,
    required this.focus,
    super.key,
  });

  final bool typing;
  final MascotMeal meal;
  final MascotFocus focus;

  @override
  State<LoginMascot> createState() => _LoginMascotState();
}

class _LoginMascotState extends State<LoginMascot>
    with SingleTickerProviderStateMixin {
  static const _asset = AssetImage('assets/images/mascot_meal_atlas.webp');
  late MascotMotion _motion;
  late final _ticker = createTicker(_advance);
  late final _imageListener = ImageStreamListener(_receiveImage);
  ImageStream? _stream;
  ImageInfo? _atlas;
  Duration? _lastTick;
  late final AppLifecycleListener _lifecycle;
  bool _foreground = true;
  bool? _tickerEnabled;

  MascotMotion _makeMotion() => MascotMotion(widget.meal)
    ..typing = widget.typing
    ..focus = widget.focus;

  @override
  void initState() {
    super.initState();
    _motion = _makeMotion();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        _lastTick = null;
      },
    );
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (enabled != _tickerEnabled) _lastTick = null;
    _tickerEnabled = enabled;
    final stream = _asset.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_imageListener);
    _stream = stream..addListener(_imageListener);
  }

  @override
  void didUpdateWidget(LoginMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.meal != widget.meal) {
      _motion.dispose();
      _motion = _makeMotion();
      _lastTick = null;
    } else {
      _motion.typing = widget.typing;
      _motion.focus = widget.focus;
    }
  }

  void _advance(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null || _atlas == null || !_foreground) return;
    final dt = (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond;
    _motion.advance(dt);
  }

  void _receiveImage(ImageInfo image, bool synchronous) {
    _atlas?.dispose();
    if (synchronous) {
      _atlas = image;
    } else {
      setState(() => _atlas = image);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_imageListener);
    _atlas?.dispose();
    _lifecycle.dispose();
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _atlas?.image;
    final still = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: widget.meal,
      builder: (context, _) => Semantics(
        image: true,
        label: widget.meal.finished
            ? 'The boy has finished his chicken.'
            : widget.typing || widget.meal.finishing
            ? 'Boy eating a chicken drumstick.'
            : 'Boy holding his chicken at the table.',
        child: image == null
            ? Image.asset(
                'assets/images/mascot_meal_idle.webp',
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              )
            : RepaintBoundary(
                child: CustomPaint(
                  painter: _MascotPainter(image, _motion, still),
                ),
              ),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.sheet, this.pose, this.still) : super(repaint: pose);

  final ui.Image sheet;
  final MascotMotion pose;
  final bool still;
  final _ink = Paint()..filterQuality = FilterQuality.medium;

  static const _armOrigins = [
    Offset(1024, 0),
    Offset(1536, 0),
    Offset(1024, 512),
    Offset(1536, 512),
    Offset(0, 1024),
    Offset(512, 1024),
    Offset(1024, 1024),
  ];
  // Bite edges measured in the six photographic forearm sprites.
  static const _tips = [
    Offset(461, 57),
    Offset(441, 76),
    Offset(420, 88),
    Offset(388, 86),
    Offset(376, 97),
    Offset(365, 112),
  ];
  static const _elbow = Offset(222, 832);
  static const _sleevePivot = Offset(74, 415);
  static const _lip = Offset(521, 527);
  static const _base = Rect.fromLTWH(0, 0, 960, 1024);
  static const _mouth = Rect.fromLTWH(409, 482, 208, 80);
  static const _eyes = Rect.fromLTWH(367, 364, 290, 104);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (side <= 0) return;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 1024);
    canvas.translate(32, 0);
    final lean = still
        ? (pose.cheekRest >= .5 ? 16 : 0)
        : (16 * MascotMotion.ease(pose.cheekRest)).round();
    final mouth = still
        ? 0.0
        : pose.sadness >= MascotMotion.sadFaceThreshold
        ? 17.0
        : (9 * pose.jaw).clamp(0.0, 3.1).toDouble();
    if (lean == 0) {
      canvas.drawImageRect(sheet, _base, _base, _ink);
      _drawSoftMouth(canvas, mouth);
      final blink = still ? 0 : pose.blink;
      final gaze = still
          ? 0
          : blink > 0
          ? 24 + blink
          : (pose.lookDown * 4).round() * 5 + (pose.lookLeft * 4).round();
      _faceTile(canvas, _eyes, (gaze % 7) * 292.0, 1712 + (gaze ~/ 7) * 108.0);
    } else {
      final tile = Rect.fromLTWH(
        2048.0 + (lean % 4) * 378,
        (lean ~/ 4) * 404.0,
        375,
        400,
      );
      canvas.drawImageRect(sheet, tile, _base, _ink);
      if (lean >= 13) _drawFormGaze(canvas, tile, lean);
    }
    _drawArm(canvas);
    canvas.restore();
  }

  void _drawSoftMouth(Canvas canvas, double mouth) {
    final low = mouth.floor();
    final high = mouth.ceil();
    _faceTile(canvas, _mouth, (low % 9) * 212.0, 1540 + (low ~/ 9) * 84.0);
    if (high == low) return;
    canvas.drawImageRect(
      sheet,
      Rect.fromLTWH(
        (high % 9) * 212.0,
        1540 + (high ~/ 9) * 84.0,
        _mouth.width,
        _mouth.height,
      ),
      _mouth,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Colors.white.withValues(alpha: mouth - low),
    );
  }

  // The last four hand-on-cheek sprites originally look sideways. Warp just
  // the eye interiors toward the centre of the form, preserving the artwork,
  // eyelids, head tilt, hand and all other facial features.
  void _drawFormGaze(Canvas canvas, Rect tile, int lean) {
    const eyes = <List<Rect>>[
      [Rect.fromLTRB(158, 165, 190, 184), Rect.fromLTRB(217, 173, 247, 191)],
      [Rect.fromLTRB(160, 165, 193, 186), Rect.fromLTRB(219, 177, 250, 196)],
      [Rect.fromLTRB(163, 166, 195, 189), Rect.fromLTRB(222, 181, 252, 200)],
      [Rect.fromLTRB(166, 167, 199, 191), Rect.fromLTRB(225, 184, 255, 203)],
    ];
    canvas.save();
    canvas.scale(_base.width / 375, _base.height / 400);
    for (final eye in eyes[lean - 13]) {
      // An edge-anchored two-part warp moves the iris a few source pixels
      // inward. Clip the change inside the existing eye opening.
      final pivot = eye.left + eye.width * .72;
      final shifted = pivot - eye.width * .14;
      final clip = Path()
        ..moveTo(eye.left + 2, eye.top + eye.height * .24)
        ..quadraticBezierTo(
          eye.center.dx,
          eye.top - 1,
          eye.right - 2,
          eye.top + eye.height * .42,
        )
        ..quadraticBezierTo(
          eye.right - 3,
          eye.bottom - 1,
          eye.center.dx,
          eye.bottom - 1,
        )
        ..quadraticBezierTo(
          eye.left + 2,
          eye.bottom - 3,
          eye.left + 2,
          eye.top + eye.height * .24,
        )
        ..close();
      canvas.save();
      canvas.clipPath(clip);
      final a = Rect.fromLTRB(eye.left, eye.top, pivot, eye.bottom);
      final b = Rect.fromLTRB(pivot, eye.top, eye.right, eye.bottom);
      canvas.drawImageRect(
        sheet,
        a.shift(tile.topLeft),
        Rect.fromLTRB(eye.left, eye.top, shifted, eye.bottom),
        _ink,
      );
      canvas.drawImageRect(
        sheet,
        b.shift(tile.topLeft),
        Rect.fromLTRB(shifted, eye.top, eye.right, eye.bottom),
        _ink,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void _faceTile(Canvas canvas, Rect target, double x, double y) {
    canvas.drawImageRect(
      sheet,
      Rect.fromLTWH(x, y, target.width, target.height),
      target,
      _ink,
    );
  }

  void _drawArm(Canvas canvas) {
    final stage = math.min(pose.meal.bites, _tips.length - 1);
    final tip = _tips[stage];
    final from = tip - _sleevePivot;
    final to = _lip - _elbow;
    final endAngle = to.direction - from.direction;
    final endScale = to.distance / from.distance;
    final t = still ? 0.0 : MascotMotion.ease(pose.lift);
    final contact = still ? 0.0 : pose.contact;
    const restAngle = math.pi / 5;
    final angle =
        restAngle +
        (endAngle - restAngle) * t -
        (1.3 * math.pi / 180) * contact;
    final scale = (.785 + (endScale - .785) * t) * (1 + .013 * contact);
    final src = _armOrigins[pose.meal.bites] & const Size.square(512);
    canvas.save();
    canvas.translate(_elbow.dx, _elbow.dy);
    canvas.rotate(angle);
    canvas.scale(scale);
    canvas.drawImageRect(
      sheet,
      src,
      (-_sleevePivot) & const Size.square(512),
      _ink,
    );
    canvas.restore();
    if (pose.steam > 0) {
      final stage = pose.meal.bites;
      final rim = _rims[stage];
      final local = angle < .15
          ? Offset.lerp(
              rim[0],
              rim[1],
              ((angle + .35) / .50).clamp(0.0, 1.0).toDouble(),
            )!
          : Offset.lerp(
              rim[1],
              rim[2],
              ((angle - .15) / .48).clamp(0.0, 1.0).toDouble(),
            )!;
      final v = (local - _sleevePivot) * scale;
      final source =
          _elbow +
          Offset(
            v.dx * math.cos(angle) - v.dy * math.sin(angle),
            v.dx * math.sin(angle) + v.dy * math.cos(angle),
          );
      _drawSteam(canvas, source, t);
    }
  }

  // Crown of each remaining serving measured at three forearm angles.
  static const _rims = [
    [Offset(443, 52), Offset(421, 49), Offset(385, 68)],
    [Offset(405, 58), Offset(401, 56), Offset(381, 70)],
    [Offset(392, 75), Offset(380, 71), Offset(373, 76)],
    [Offset(379, 88), Offset(368, 86), Offset(362, 88)],
    [Offset(370, 100), Offset(362, 99), Offset(351, 103)],
    [Offset(357, 113), Offset(349, 113), Offset(342, 115)],
  ];

  void _drawSteam(Canvas canvas, Offset root, double lift) {
    final clock = still ? .64 : pose.clock;
    final strength = (1 - .87 * lift) * (1 - .07 * pose.meal.bites);
    for (var i = 0; i < 3; i++) {
      final phase = (clock / (1.38 + i * .16) + i / 3) % 1;
      final height = 72 + i * 7.0;
      final a = math.max(0.0, phase - .54);
      final b = math.min(1.0, phase + .13);
      Offset point(double t) =>
          root +
          Offset(
            (i - 1) * 10 +
                (8 + 9 * t) * math.sin(6 * t + clock * 1.65 + i * 2) +
                7 * t,
            -4 - t * height,
          );
      final path = Path()..moveTo(point(a).dx, point(a).dy);
      for (var j = 1; j <= 12; j++) {
        final p = point(a + (b - a) * j / 12);
        path.lineTo(p.dx, p.dy);
      }
      final alpha = strength * (.22 + .53 * math.sin(math.pi * phase));
      final vapor = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7
        ..color = const Color(0xff94694d).withValues(alpha: alpha * .30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
      canvas.drawPath(path, vapor);
      vapor
        ..maskFilter = null
        ..strokeWidth = 3.8
        ..color = const Color(0xfffff8e4).withValues(alpha: alpha);
      canvas.drawPath(path, vapor);
    }
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      sheet != old.sheet || pose != old.pose || still != old.still;
}
