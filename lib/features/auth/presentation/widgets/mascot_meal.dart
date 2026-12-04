import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum MascotFocus { none, email, password }

enum _MealPhase { resting, approach, bite, chew }

/// One chicken leg per onboarding session, shared across both auth forms.
class MascotMeal extends ChangeNotifier {
  static const biteCount = 6;
  static const typingBiteLimit = 4;

  int _bites = 0;
  bool _started = false;
  bool _submitted = false;

  int get bites => _bites;
  bool get started => _started;
  bool get finished => _bites == biteCount;
  bool get finishing => _submitted && !finished;
  bool get canBite => _bites < (_submitted ? biteCount : typingBiteLimit);

  void start() {
    if (_started) return;
    _started = true;
    notifyListeners();
  }

  /// Release the reserved portion only after valid credentials are submitted.
  void allowFinalBites() {
    if (_submitted) return;
    _submitted = true;
    notifyListeners();
  }

  /// Only a completed mouth contact can consume food. Never a timer alone.
  bool takeBite() {
    if (!canBite) return false;
    _bites++;
    notifyListeners();
    return true;
  }
}

/// Raises the food once, then keeps it near the mouth while typing.
class MascotMotion extends ChangeNotifier {
  MascotMotion(this.meal);

  static const liftSeconds = .88;
  static const lowerSeconds = .30;
  static const _contactSeconds = .42;
  static const sadFaceThreshold = .6;
  static const cheekRestDelay = 2.0;
  static const _biteAt = .28;
  static const _chewSeconds = 1.85;
  static const nearMouthHold = .76;

  final MascotMeal meal;
  bool typing = false;
  MascotFocus _focus = MascotFocus.none;
  double _focusSince = 0;
  _MealPhase _phase = _MealPhase.resting;
  double _time = 0;
  bool _committed = false;
  double _approachFrom = 0;

  double lift = 0;
  double contact = 0;
  double jaw = 0;
  double sadness = 0;
  double cheekRest = 0;
  double _sadVisibleFor = 0;
  bool _returningFromRest = false;
  double clock = 0;
  double lookLeft = 0;
  double lookDown = 1;

  bool get chewing => _phase == _MealPhase.chew;
  bool get biting => _phase == _MealPhase.bite;

  double get steam => meal.finished ? 0 : 1.0;
  bool get waitingForSubmission => !meal.canBite && !meal.finished;

  set focus(MascotFocus value) {
    if (_focus == value) return;
    _focus = value;
    _focusSince = clock;
  }

  int get blink {
    if (biting) return 0;
    final t = (clock + 1.38) % 4.13;
    if (t >= .19) return 0;
    return (3 * math.sin(math.pi * t / .19)).round();
  }

  void _enter(_MealPhase phase) {
    _phase = phase;
    _time = 0;
    if (phase == _MealPhase.approach) _approachFrom = lift;
    if (phase == _MealPhase.bite) _committed = false;
  }

  static double ease(double x) {
    final t = x.clamp(0.0, 1.0).toDouble();
    return t * t * (3 - 2 * t);
  }

  double _move(double value, double target, double delta) => value < target
      ? math.min(target, value + delta)
      : math.max(target, value - delta);

  void advance(double seconds) {
    if (seconds <= 0 || !seconds.isFinite) return;
    var left = seconds;
    while (left > 1e-8) {
      final dt = math.min(left, .02);
      left -= dt;
      _step(dt);
    }
    notifyListeners();
  }

  void _step(double dt) {
    clock += dt;
    final active = typing || meal.finishing;
    final wantsBite = active && !meal.finished;
    if (wantsBite) meal.start();
    // Finish the last jaw movement after the sixth bite has been committed.
    final finalChew = meal.finished && (chewing || biting);
    if (!active && !finalChew && _phase != _MealPhase.resting) {
      _enter(_MealPhase.resting);
    }
    if (wantsBite && _phase == _MealPhase.resting) {
      _returningFromRest = cheekRest > .01;
      _enter(_MealPhase.approach);
    }
    if (active || (_returningFromRest && cheekRest > 0)) {
      cheekRest = _move(cheekRest, 0, dt / .32);
    }

    _time += dt;
    switch (_phase) {
      case _MealPhase.resting:
        lift = _move(lift, 0, dt / lowerSeconds);
        contact = _move(contact, 0, dt / .10);
        jaw = _move(jaw, 0, dt * 8);
        break;
      case _MealPhase.approach:
        // His free palm releases the cheek before the chicken reaches his lips.
        if (cheekRest < .12) {
          final duration = _returningFromRest ? .68 : liftSeconds;
          // A small near-mouth reach is slower than the original plate-to-mouth
          // loop. On the first reach, the hand still lifts from the table.
          lift = _move(lift, 1, dt * (1 - _approachFrom) / duration);
        }
        jaw = _move(jaw, .34 * ease((lift - .72) / .28), dt * 2);
        if (lift >= 1) {
          _returningFromRest = false;
          _enter(_MealPhase.bite);
        }
        break;
      case _MealPhase.bite:
        contact = ease(_time / .12) * (1 - ease((_time - .31) / .11));
        jaw = .34 - .15 * ease((_time - .16) / .23);
        if (!_committed && _time >= _biteAt) {
          _committed = true;
          meal.takeBite();
        }
        if (_time >= _contactSeconds) _enter(_MealPhase.chew);
        break;
      case _MealPhase.chew:
        contact = 0;
        final rest = meal.finished ? 0.0 : nearMouthHold;
        lift = 1 - (1 - rest) * ease(_time / .55);
        final pulse = .5 - .5 * math.cos(2 * math.pi * _time / .72);
        // Tiny, centred jaw movement; never exaggerate the cheeks.
        jaw = _time < .22
            ? .19 * (1 - ease(_time / .22))
            : .06 + .19 * pulse * (1 - .18 * ease(_time / _chewSeconds));
        if (_time >= _chewSeconds) {
          _enter(wantsBite ? _MealPhase.approach : _MealPhase.resting);
        }
        break;
    }
    final paused =
        !active &&
        !meal.finished &&
        meal.started &&
        _phase == _MealPhase.resting &&
        lift < .18;
    final previousSadness = sadness;
    sadness = _move(sadness, paused ? 1 : 0, dt / .28);
    if (paused && sadness >= sadFaceThreshold) {
      final visibleStep =
          dt - math.max(0.0, sadFaceThreshold - previousSadness) * .28;
      _sadVisibleFor += math.max(0.0, visibleStep);
      if (_sadVisibleFor > cheekRestDelay) {
        cheekRest = _move(
          cheekRest,
          1,
          math.min(visibleStep, _sadVisibleFor - cheekRestDelay) / .62,
        );
      }
    } else {
      _sadVisibleFor = 0;
    }
    _updateGaze(dt);
  }

  void _updateGaze(double dt) {
    final sinceFocus = (clock - _focusSince) % 4.8;
    final atFood = biting || (_phase == _MealPhase.approach && lift > .5);
    final restingSad = sadness >= sadFaceThreshold;
    final atVisitor =
        !restingSad &&
        (meal.finished ||
            (chewing && _time > .55) ||
            (!meal.finishing &&
                (_focus == MascotFocus.none
                    ? clock % 4.6 > 1.55 && clock % 4.6 < 3.15
                    : sinceFocus > 3.40 && sinceFocus < 4.18)));
    final atForm =
        !restingSad && !atFood && !atVisitor && _focus != MascotFocus.none;
    // The email form is below the right-hand mascot. A paused boy looks
    // down towards the form rather than turning his gaze to the far side.
    final targetDown = restingSad
        ? .94
        : atFood
        ? 1.0
        : atVisitor
        ? 0.0
        : _focus == MascotFocus.email
        ? .72
        : 1.0;
    final k = 1 - math.exp(-7 * dt);
    lookLeft +=
        ((restingSad
                ? .12
                : atForm
                ? 1.0
                : 0.0) -
            lookLeft) *
        k;
    lookDown += (targetDown - lookDown) * k;
  }
}
