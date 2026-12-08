import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oxro/app/repositories/auth_repo.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:oxro/features/auth/presentation/widgets/login_mascot.dart';
import 'package:oxro/features/auth/presentation/widgets/mascot_meal.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const _navy = Color(0xff0a1535);
  static const _blue = Color(0xff1d4ed8);
  static const _sky = Color(0xff38bdf8);
  static const _muted = Color(0xff434655);
  static const _outline = Color(0xffc3c5d7);
  static const _ink = Color(0xff191c2b);
  static const _gradient = LinearGradient(colors: [Color(0xff0f1e4a), _blue]);
  static const _asset = 'assets/login/';

  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late final AnimationController _intro;
  bool _hidden = true;
  bool _busy = false;
  bool _remember = false;
  String? _error;
  MascotFocus _mascotFocus = MascotFocus.none;
  bool _typing = false;
  Timer? _idleTimer;
  late final MascotMeal _meal = MascotMeal();
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 660),
    )..forward();
    _emailFocus.addListener(_focusChanged);
    _passwordFocus.addListener(_focusChanged);
  }

  void _focusChanged() => setState(() {
    _mascotFocus = _emailFocus.hasFocus
        ? MascotFocus.email
        : _passwordFocus.hasFocus
        ? MascotFocus.password
        : MascotFocus.none;
  });

  void _registerTyping(String _) {
    _idleTimer?.cancel();
    if (!_typing) setState(() => _typing = true);
    _idleTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(_stopTyping);
    });
  }

  void _stopTyping() {
    _idleTimer?.cancel();
    _typing = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) _intro.value = 1;
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _emailFocus.removeListener(_focusChanged);
    _passwordFocus.removeListener(_focusChanged);
    _intro.dispose();
    _meal.dispose();
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String? _checkEmail(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((value ?? '').trim())
      ? null
      : 'Please enter a valid email address.';
  String? _checkPassword(String? value) => (value ?? '').length >= 6
      ? null
      : 'Please enter your password (at least 6 characters).';

  void _message(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _finishDemo(
    String name, {
    String? email,
    bool waitForMeal = true,
  }) async {
    _meal.allowFinalBites();
    if (waitForMeal && !_reduceMotion) {
      for (var tick = 0; mounted && !_meal.finished && tick < 190; tick++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (mounted && _meal.finished) {
        await Future<void>.delayed(const Duration(milliseconds: 1800));
      }
    }
    if (!mounted) return;
    await ProfileStore.instance.save(name: name, email: email);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) {
      if (_checkEmail(_email.text) != null) {
        _emailFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _stopTyping();
      _busy = true;
    });
    try {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      final email = _email.text.trim();
      final name = email.contains('@') ? email.split('@').first : 'OXRO User';
      await _finishDemo(name, email: email);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to sign in. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _stopTyping();
      _busy = true;
      _error = null;
    });
    try {
      final result = await AuthRepo().googleSignIn();
      if (!mounted) return;
      final error = result.$1;
      final email = result.$2;
      final name = result.$3;
      if (error != null) {
        _message(error);
        return;
      }
      final safeName = (name ?? '').trim().isEmpty ? 'OXRO User' : name!.trim();
      await _finishDemo(safeName, email: email, waitForMeal: false);
    } catch (_) {
      if (mounted) _message('Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _action(String name) {
    FocusScope.of(context).unfocus();
    setState(_stopTyping);
    _message('$name — integration pending.');
  }

  Widget _glide(int delay, Widget child) => AnimatedBuilder(
    animation: _intro,
    child: child,
    builder: (_, child) {
      final t = ((_intro.value * 660 - delay) / 420).clamp(0.0, 1.0).toDouble();
      final eased = Curves.easeOutCubic.transform(t);
      return Opacity(
        opacity: eased,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - eased)),
          child: child,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
    child: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: ColoredBox(
            color: _navy,
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, size) {
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: size.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _hero(size.maxWidth)),
                            _sheet(),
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

  Widget _hero(double width) => Container(
    constraints: const BoxConstraints(minHeight: 274),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff050d26), Color(0xff0b1e4f), Color(0xff1d4ed8)],
        stops: [0, .48, 1],
      ),
    ),
    child: Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _GlowPainter())),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 42),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _glide(
                0,
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _sky, width: 1.5),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x40000000),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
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
                              style: TextStyle(color: _sky),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _pill('HOT & FRESH', dot: true),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _glide(
                40,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _pill("CHEF'S KITCHEN"),
                            const SizedBox(height: 8),
                            const Text(
                              'Hello!',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                height: 1.22,
                                letterSpacing: -.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text.rich(
                              TextSpan(
                                text: 'Welcome to ',
                                children: [
                                  TextSpan(
                                    text: 'OXRO Food',
                                    style: TextStyle(
                                      color: _sky,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              style: TextStyle(
                                color: Color(0xfff1f5ff),
                                fontSize: 14,
                                height: 1.42,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              decoration: const BoxDecoration(
                                border: Border(
                                  left: BorderSide(color: _sky, width: 2),
                                ),
                              ),
                              padding: const EdgeInsets.only(left: 10),
                              child: const Text(
                                '"Good food is the secret ingredient to a happy day."',
                                style: TextStyle(
                                  color: Color(0xfff1f5ff),
                                  fontSize: 12,
                                  height: 1.5,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: math.min(160.0, (width - 48) * .44),
                      height: math.min(160.0, (width - 48) * .44),
                      child: _boy(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _pill(String text, {bool dot = false}) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: dot ? 10 : 9,
      vertical: dot ? 5 : 3,
    ),
    decoration: BoxDecoration(
      color: dot ? const Color(0x3338bdf8) : const Color(0xbf0a1f44),
      borderRadius: BorderRadius.circular(40),
      border: Border.all(color: const Color(0x7360a5fa)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          const DecoratedBox(
            decoration: BoxDecoration(color: _sky, shape: BoxShape.circle),
            child: SizedBox(width: 8, height: 8),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          text,
          style: TextStyle(
            color: dot ? const Color(0xffbae6fd) : const Color(0xff93c5fd),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: .25,
          ),
        ),
      ],
    ),
  );

  Widget _boy() => RepaintBoundary(
    child: LoginMascot(typing: _typing, meal: _meal, focus: _mascotFocus),
  );

  Widget _sheet() => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      boxShadow: [
        BoxShadow(
          color: Color(0x30000000),
          blurRadius: 24,
          offset: Offset(0, -6),
        ),
      ],
    ),
    padding: EdgeInsets.fromLTRB(
      24,
      24,
      24,
      24 + MediaQuery.of(context).padding.bottom,
    ),
    child: Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _glide(
              40,
              Column(
                children: [
                  Container(
                    width: 56,
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: _gradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Login',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _glide(
              80,
              _field(
                label: 'Email',
                hint: 'you@oxrofood.com',
                controller: _email,
                focus: _emailFocus,
                icon: Icons.mail_outline_rounded,
                accent: const Color(0xff0f1e4a),
                validator: _checkEmail,
              ),
            ),
            const SizedBox(height: 16),
            _glide(
              120,
              _field(
                label: 'Password',
                hint: 'Enter your password',
                controller: _password,
                focus: _passwordFocus,
                icon: Icons.lock_outline_rounded,
                accent: _blue,
                validator: _checkPassword,
                password: true,
              ),
            ),
            const SizedBox(height: 8),
            _glide(
              120,
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () => setState(() => _remember = !_remember),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 40,
                          child: Checkbox(
                            value: _remember,
                            activeColor: const Color(0xff0f1e4a),
                            side: const BorderSide(color: _outline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            visualDensity: VisualDensity.compact,
                            onChanged: (v) =>
                                setState(() => _remember = v ?? false),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Remember me',
                          style: TextStyle(color: _muted, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _action('Forgot Password'),
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Color(0xffba1a1a),
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            _glide(
              160,
              Container(
                height: 52,
                decoration: BoxDecoration(
                  gradient: _gradient,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x301d4ed8),
                      blurRadius: 12,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('login_otp'),
                    onTap: _busy ? null : _submit,
                    borderRadius: BorderRadius.circular(40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_busy)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        if (_busy) const SizedBox(width: 8),
                        Text(
                          _busy ? 'Signing in...' : 'Login',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (!_busy) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _glide(
              200,
              const Row(
                children: [
                  Expanded(child: Divider(color: _outline, height: 1)),
                  SizedBox(width: 16),
                  Text(
                    'Or continue with',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                  SizedBox(width: 16),
                  Expanded(child: Divider(color: _outline, height: 1)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _glide(
              200,
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _social(
                    'google.png',
                    'Google',
                    _google,
                    key: const ValueKey('login_google'),
                  ),
                  const SizedBox(width: 20),
                  _social(
                    'apple.png',
                    'Apple',
                    () => _action('Continue with Apple'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _glide(
              240,
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  const Text(
                    "Don't have an account?",
                    style: TextStyle(fontSize: 14, color: _muted),
                  ),
                  TextButton(
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      setState(_stopTyping);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SignUpScreen(),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Sign Up',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focus,
    required IconData icon,
    required Color accent,
    required String? Function(String?) validator,
    bool password = false,
  }) {
    OutlineInputBorder border(Color c, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(32),
          borderSide: BorderSide(color: c, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: ValueKey(password ? 'login_password' : 'login_phone'),
          controller: controller,
          focusNode: focus,
          obscureText: password && _hidden,
          enabled: !_busy,
          keyboardType: password
              ? TextInputType.visiblePassword
              : TextInputType.emailAddress,
          autofillHints: password
              ? const [AutofillHints.password]
              : const [AutofillHints.email],
          textInputAction: password
              ? TextInputAction.done
              : TextInputAction.next,
          autocorrect: false,
          enableSuggestions: !password,
          onChanged: _registerTyping,
          onFieldSubmitted: (_) {
            if (password) {
              _submit();
            } else {
              _passwordFocus.requestFocus();
            }
          },
          validator: validator,
          style: const TextStyle(color: _ink, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xff747688), fontSize: 14),
            filled: true,
            fillColor: const Color(0xfff3f2ff),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 16,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent.withAlpha(26),
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: Icon(icon, color: accent, size: 18),
                ),
              ),
            ),
            suffixIcon: password
                ? IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: _muted,
                      size: 20,
                    ),
                  )
                : null,
            enabledBorder: border(Colors.transparent),
            focusedBorder: border(accent, 1.5),
            errorBorder: border(const Color(0xffba1a1a)),
            focusedErrorBorder: border(const Color(0xffba1a1a), 1.5),
            disabledBorder: border(Colors.transparent),
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }

  Widget _social(String file, String name, VoidCallback? action, {Key? key}) =>
      Material(
        key: key,
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: _outline)),
        elevation: 1,
        child: IconButton(
          tooltip: 'Continue with $name',
          onPressed: action,
          icon: Image.asset('$_asset$file', width: 20, height: 20),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      );
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter();
  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withAlpha(0)],
          ).createShader(rect),
      );
    }

    glow(Offset(size.width, 0), size.width * .82, const Color(0x5538bdf8));
    glow(
      Offset(0, size.height * .34),
      size.width * .65,
      const Color(0xc009183e),
    );
    glow(
      Offset(size.width * .9, size.height),
      size.width * .75,
      const Color(0x4560a5fa),
    );
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) => false;
}
