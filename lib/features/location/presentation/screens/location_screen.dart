import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/widgets/oxro_login_theme.dart';
import 'package:oxro/features/auth/presentation/screens/login_screen.dart';

/// Requests foreground permission only. No coordinates are read or stored.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key, this.onComplete, this.requestPermission});

  final ValueChanged<bool>? onComplete;
  final Future<LocationPermission> Function()? requestPermission;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _intro;
  bool _introStarted = false;
  bool _leaving = false;
  bool _busy = false, _granted = false, _skipped = false, _settings = false;
  String? _message;
  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool _allowed(LocationPermission p) =>
      p == LocationPermission.whileInUse || p == LocationPermission.always;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      _introStarted = true;
    } else if (!_introStarted) {
      _introStarted = true;
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _settings && !_busy && _mobile) {
      _checkAfterSettings();
    }
  }

  Future<void> _checkAfterSettings() async {
    try {
      final p = await Geolocator.checkPermission();
      if (mounted && !_granted && _allowed(p)) {
        _complete(true);
      }
    } catch (_) {
      // Allow the user to retry.
    }
  }

  void _complete(bool granted) {
    if (!mounted || _leaving) return;
    _leaving = widget.onComplete != null;
    setState(() {
      _granted = granted;
      _skipped = !granted;
      _settings = false;
      _message = null;
    });
    widget.onComplete?.call(granted);
    if (widget.onComplete == null) {
      _goLogin();
    }
  }

  void _goLogin() {
    replaceScreen(context, const LoginScreen());
  }

  Future<void> _enable() async {
    if (_busy || _granted || _leaving) return;
    setState(() {
      _busy = true;
      _skipped = false;
      _message = null;
    });
    try {
      if (widget.requestPermission == null && !_mobile) {
        setState(
          () => _message =
              'Location permission is available in the Android/iOS app. This is a preview.',
        );
        return;
      }
      if (_settings && widget.requestPermission == null) {
        final opened = await Geolocator.openAppSettings();
        if (!mounted) return;
        if (!opened) {
          setState(
            () =>
                _message = 'Open your phone settings to allow location access.',
          );
        }
        return;
      }
      var permission = widget.requestPermission != null
          ? await widget.requestPermission!()
          : await Geolocator.checkPermission();
      if (widget.requestPermission == null &&
          permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (_allowed(permission)) {
        _complete(true);
      } else {
        setState(() {
          _settings = permission == LocationPermission.deniedForever;
          _message = _settings
              ? 'Location access is blocked. You can allow it in app settings.'
              : 'Location access was not granted. Try again or continue without location.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _message = 'Could not request location access. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _enter(
    Widget child,
    double start,
    double end, {
    double distance = 20,
    bool scale = false,
  }) {
    final progress = _intro.drive(
      CurveTween(curve: Interval(start, end, curve: Curves.easeOutCubic)),
    );
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final t = progress.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, distance * (1 - t)),
            child: Transform.scale(
              scale: scale ? .90 + .10 * t : 1,
              child: child,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: const Color(0xff0b1e4f),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: Scaffold(
      backgroundColor: const Color(0xff050d26),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: OxroLoginSurface(
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, size) {
                  final artSize = (size.maxWidth * .64)
                      .clamp(150.0, 250.0)
                      .toDouble();
                  final artHeight = artSize * 629 / 800;
                  final headlineSize = (size.maxWidth * .105)
                      .clamp(30.0, 46.0)
                      .toDouble();
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: size.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _enter(
                              Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(
                                        color: const Color(0xff60a5fa),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(7),
                                      child: Image.asset(
                                        'assets/logo.png',
                                        fit: BoxFit.cover,
                                        semanticLabel: 'OXRO Food app logo',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        text: 'OXRO ',
                                        children: [
                                          TextSpan(
                                            text: 'Food',
                                            style: TextStyle(
                                              color: Color(0xff60a5fa),
                                            ),
                                          ),
                                        ],
                                      ),
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              0,
                              .35,
                            ),
                            const SizedBox(height: 30),
                            Column(
                              children: [
                                if (_granted)
                                  const Text(
                                    'Location Enabled',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                else ...[
                                  _enter(
                                    Text(
                                      'Enable',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: headlineSize,
                                        fontWeight: FontWeight.w800,
                                        height: 1.05,
                                        letterSpacing: -1.2,
                                      ),
                                    ),
                                    .08,
                                    .48,
                                    scale: true,
                                  ),
                                  _enter(
                                    Text(
                                      'Location',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: const Color(0xffffb13d),
                                        fontSize: headlineSize + 4,
                                        fontWeight: FontWeight.w800,
                                        height: 1.08,
                                        letterSpacing: -1.4,
                                      ),
                                    ),
                                    .20,
                                    .62,
                                    scale: true,
                                  ),
                                ],
                                const SizedBox(height: 18),
                                _enter(
                                  Text(
                                    _granted
                                        ? 'Location access is allowed while using OXRO Food.'
                                        : 'Turn on location access to discover nearby restaurants and local offers.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xffdbeafe),
                                      fontSize: 15,
                                      height: 1.5,
                                    ),
                                  ),
                                  .34,
                                  .75,
                                ),
                                const SizedBox(height: 12),
                                _enter(
                                  SizedBox(
                                    width: artSize,
                                    height: artHeight,
                                    child: Image.asset(
                                      'assets/location/location_hero.webp',
                                      width: artSize,
                                      height: artHeight,
                                      fit: BoxFit.contain,
                                      semanticLabel:
                                          'Blue location pin on a digital route map',
                                    ),
                                  ),
                                  .40,
                                  .88,
                                  distance: 12,
                                  scale: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Column(
                              children: [
                                if (_message != null) ...[
                                  Text(
                                    _message!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xffdbeafe),
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                _enter(
                                  SizedBox(
                                    width: double.infinity,
                                    height: 56,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(40),
                                        border: Border.all(
                                          color: const Color(0xff60a5fa),
                                        ),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xff071230),
                                            Color(0xff1d4ed8),
                                            Color(0xff0ea5e9),
                                          ],
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x332563eb),
                                            blurRadius: 16,
                                            offset: Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            40,
                                          ),
                                          onTap: _busy || _granted || _leaving
                                              ? null
                                              : _enable,
                                          child: Center(
                                            child: _busy
                                                ? const SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                  )
                                                : Text(
                                                    _granted
                                                        ? 'Location access granted'
                                                        : _settings
                                                        ? 'Open Settings'
                                                        : 'Enable Location',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  .64,
                                  1,
                                  distance: 14,
                                ),
                                if (!_granted &&
                                    !_skipped &&
                                    _message != null) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _complete(false),
                                    child: const Text(
                                      'Maybe Later',
                                      style: TextStyle(
                                        color: Color(0xffbfdbfe),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
