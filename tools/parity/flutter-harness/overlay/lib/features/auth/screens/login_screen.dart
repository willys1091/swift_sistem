import 'dart:async';
import 'package:sistem_aglift/debug_env.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/features/auth/providers/auth_provider.dart';
import 'package:sistem_aglift/features/auth/widgets/auth_text_field.dart';
import 'package:sistem_aglift/features/dashboard/screens/dashboard_screen.dart';
import 'package:sistem_aglift/features/entity/providers/entity_provider.dart';
import 'package:sistem_aglift/features/entity/screens/entity_screen.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';

class LoginScreen extends StatefulWidget {
  final bool playIntro;

  const LoginScreen({super.key, this.playIntro = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static const _navy = Color(0xFF00386B);
  static const _steel = Color(0xFFB8D2EC);
  static const _logoAsset = 'assets/images/logo.png';
  static const _discCurve = Cubic(0.2, 0.85, 0.25, 1.0);

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _submitting = false;
  bool _showError = false;
  String? _errorMessage;
  String? _version;

  static bool _aglLoginFired = false;

  void _aglLoginHook() {
    final raw = aglDebugEnv['AGLIFT_LOGIN_FORM'];
    if (raw == null || _aglLoginFired) return;
    _aglLoginFired = true;
    final cut = raw.indexOf('|');
    final email = cut < 0 ? raw : raw.substring(0, cut);
    final password = cut < 0 ? '' : raw.substring(cut + 1);
    final delay = double.tryParse(aglDebugEnv['AGLIFT_LOGIN_DELAY'] ?? '') ?? 2.0;
    Timer(Duration(milliseconds: (delay * 1000).round()), () {
      if (!mounted) return;
      _emailCtrl.text = email;
      _passwordCtrl.text = password;
      _login();
    });
  }

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _aglLoginHook();
    if (widget.playIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_reduceMotion(context)) {
          _intro.value = 1;
        } else {
          _intro.forward();
        }
      });
    } else {
      _intro.value = 1;
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _reduceMotion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) setState(() => _version = info.version);
  }

  String? _validateEmail(String? value) {
    final l10n = AppLocalizations.of(context);
    final email = value?.trim() ?? '';
    if (email.isEmpty) return l10n.loginEmailRequired;
    if (!_emailPattern.hasMatch(email)) return l10n.loginEmailInvalid;
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return AppLocalizations.of(context).loginPasswordRequired;
    }
    return null;
  }

  void _onFieldChanged(String _) {
    if (_showError) setState(() => _showError = false);
  }

  Future<void> _login() async {
    if (_submitting) return;

    if (_autovalidateMode != AutovalidateMode.onUserInteraction) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
    }
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _showError = false;
    });

    final auth = context.read<AuthProvider>();
    final entityProvider = context.read<EntityProvider>();
    final navigator = Navigator.of(context);

    final success = await auth.login(
      _emailCtrl.text.trim(),
      _passwordCtrl.text,
    );
    if (!mounted) return;

    if (!success) {
      HapticFeedback.mediumImpact();
      setState(() {
        _submitting = false;
        _showError = true;
        _errorMessage = auth.errorMessage;
      });
      return;
    }

    TextInput.finishAutofillContext();
    final goToDashboard = await entityProvider.fetchAndAutoSelect();
    if (!mounted) return;

    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            goToDashboard ? const DashboardScreen() : const EntityScreen(),
      ),
    );
  }

  Widget _rise(double u, int row, Widget child) {
    final start = 0.4 + row * 0.055;
    final v = Curves.easeOutCubic.transform(
      Interval(start, start + 0.28).transform(u),
    );
    return Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = AppGlass.of(context);
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final isTablet = screen.width >= 600;
    final hero = _LoginHeroLayout.of(screen, padding, isLandscape);
    final logoCacheWidth = (76 * MediaQuery.devicePixelRatioOf(context))
        .round();

    final formSpacing = isLandscape ? 20.0 : 28.0;
    final buttonSpacing = isLandscape ? 20.0 : 28.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedBuilder(
        animation: _intro,
        builder: (context, _) {
          final u = _reduceMotion(context) ? 1.0 : _intro.value;
          final m = _discCurve.transform(const Interval(0.0, 0.6).transform(u));
          final start = Offset(screen.width / 2, screen.height / 2);
          final center = Offset.lerp(start, hero.discCenter, m)!;
          final scale = 1 + (hero.scale - 1) * m;
          final discR = 60 * scale;
          final logo = 76 * scale;
          final labelIn = Curves.easeOut.transform(
            const Interval(0.5, 0.8).transform(u),
          );
          final sheetIn = Curves.easeOutCubic.transform(
            const Interval(0.22, 0.75).transform(u),
          );
          final sheetShift =
              (1 - sheetIn) * (screen.height - hero.sheetTop + 40);
          // Latar navy splash (frame pertama = frame terakhir splash) memudar
          // ke wallpaper selama intro. `day`: seberapa jauh hero sudah di atas
          // wallpaper terang (tema gelap tetap 0).
          final backdrop =
              1 -
              Curves.easeInOut.transform(
                const Interval(0.1, 0.65).transform(u),
              );
          final day = glass.isDark ? 0.0 : 1 - backdrop;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: day > 0.5
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
            child: Stack(
              children: [
                if (backdrop > 0)
                  Positioned.fill(
                    child: Opacity(
                      opacity: backdrop,
                      child: CustomPaint(
                        painter: _LoginBackdropPainter(
                          glow: center,
                          glowScale: scale,
                        ),
                      ),
                    ),
                  ),
                CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: hero.sheetTop,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _LoginRingPainter(
                                      center: center,
                                      scale: scale,
                                      day: day,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: center.dx - discR,
                                  top: center.dy - discR,
                                  width: discR * 2,
                                  height: discR * 2,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color.lerp(
                                            const Color.fromRGBO(
                                              0,
                                              8,
                                              20,
                                              0.42,
                                            ),
                                            const Color.fromRGBO(
                                              30,
                                              50,
                                              110,
                                              0.30,
                                            ),
                                            day,
                                          )!,
                                          offset: const Offset(0, 10),
                                          blurRadius: 28,
                                        ),
                                        const BoxShadow(
                                          color: Color.fromRGBO(
                                            255,
                                            255,
                                            255,
                                            0.18,
                                          ),
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: center.dx - logo / 2,
                                  top: center.dy - logo / 2,
                                  width: logo,
                                  height: logo,
                                  child: Image.asset(
                                    _logoAsset,
                                    fit: BoxFit.contain,
                                    cacheWidth: logoCacheWidth,
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: hero.labelTop,
                                  child: Opacity(
                                    opacity: labelIn,
                                    child: Transform.translate(
                                      offset: Offset(0, 6 * (1 - labelIn)),
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          left: 3.2,
                                        ),
                                        child: Text(
                                          'AGLIFT',
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.inter(
                                            fontSize: 12 * hero.scale / 0.8,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 3.2,
                                            color: Color.lerp(
                                              _steel,
                                              _navy,
                                              day,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Transform.translate(
                              offset: Offset(0, sheetShift),
                              child: GlassSurface(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(30),
                                ),
                                blur: 30,
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: isTablet
                                          ? 480.0
                                          : double.infinity,
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        24,
                                        isLandscape ? 20 : 28,
                                        24,
                                        0,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          AbsorbPointer(
                                            absorbing: _submitting || u < 1,
                                            child: AutofillGroup(
                                              child: Form(
                                                key: _formKey,
                                                autovalidateMode:
                                                    _autovalidateMode,
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    _rise(
                                                      u,
                                                      0,
                                                      Text(
                                                        l10n.welcome,
                                                        style:
                                                            GoogleFonts.inter(
                                                              fontSize: 26,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              letterSpacing:
                                                                  -0.52,
                                                              color:
                                                                  glass.isDark
                                                                  ? glass.ink
                                                                  : _navy,
                                                            ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    _rise(
                                                      u,
                                                      1,
                                                      Text(
                                                        l10n.loginSubtitle,
                                                        style: TextStyle(
                                                          fontSize: 15,
                                                          height: 1.4,
                                                          color: glass.ink2,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      height: formSpacing,
                                                    ),
                                                    _rise(
                                                      u,
                                                      2,
                                                      AuthTextField(
                                                        label: l10n.email,
                                                        hint: l10n.emailHint,
                                                        controller: _emailCtrl,
                                                        focusNode: _emailFocus,
                                                        keyboardType:
                                                            TextInputType
                                                                .emailAddress,
                                                        textInputAction:
                                                            TextInputAction
                                                                .next,
                                                        autofillHints: const [
                                                          AutofillHints
                                                              .username,
                                                          AutofillHints.email,
                                                        ],
                                                        autocorrect: false,
                                                        enableSuggestions:
                                                            false,
                                                        prefixIcon: Icons
                                                            .email_outlined,
                                                        validator:
                                                            _validateEmail,
                                                        onChanged:
                                                            _onFieldChanged,
                                                        onFieldSubmitted: (_) =>
                                                            _passwordFocus
                                                                .requestFocus(),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 20),
                                                    _rise(
                                                      u,
                                                      3,
                                                      AuthTextField(
                                                        label: l10n.password,
                                                        hint: l10n
                                                            .loginPasswordHint,
                                                        controller:
                                                            _passwordCtrl,
                                                        focusNode:
                                                            _passwordFocus,
                                                        isPassword: true,
                                                        textInputAction:
                                                            TextInputAction
                                                                .done,
                                                        autofillHints: const [
                                                          AutofillHints
                                                              .password,
                                                        ],
                                                        prefixIcon: Icons
                                                            .lock_outline_rounded,
                                                        validator:
                                                            _validatePassword,
                                                        onChanged:
                                                            _onFieldChanged,
                                                        onFieldSubmitted: (_) =>
                                                            _login(),
                                                      ),
                                                    ),
                                                    AnimatedCrossFade(
                                                      duration: const Duration(
                                                        milliseconds: 200,
                                                      ),
                                                      sizeCurve: Curves.easeOut,
                                                      crossFadeState: _showError
                                                          ? CrossFadeState
                                                                .showSecond
                                                          : CrossFadeState
                                                                .showFirst,
                                                      firstChild:
                                                          const SizedBox(
                                                            width:
                                                                double.infinity,
                                                          ),
                                                      secondChild: Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              top: 16,
                                                            ),
                                                        child: _ErrorBanner(
                                                          message:
                                                              _errorMessage ??
                                                              l10n.loginFailed,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      height: buttonSpacing,
                                                    ),
                                                    _rise(
                                                      u,
                                                      4,
                                                      _LoginButton(
                                                        label: l10n.login,
                                                        isLoading: _submitting,
                                                        onPressed: _login,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _rise(
                                                      u,
                                                      5,
                                                      Center(
                                                        child: Text.rich(
                                                          TextSpan(
                                                            text:
                                                                '${l10n.loginForgotPassword} ',
                                                            children: [
                                                              TextSpan(
                                                                text: l10n
                                                                    .loginContactAdmin,
                                                                style: GoogleFonts.inter(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color:
                                                                      glass.ink,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          textAlign:
                                                              TextAlign.center,
                                                          style:
                                                              GoogleFonts.inter(
                                                                fontSize: 13,
                                                                height: 1.4,
                                                                color:
                                                                    glass.ink2,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Padding(
                                            padding: EdgeInsets.only(
                                              top: 24,
                                              bottom: 12 + padding.bottom,
                                            ),
                                            child: Opacity(
                                              opacity: labelIn,
                                              child: Text(
                                                _version == null
                                                    ? ''
                                                    : l10n.loginVersion(
                                                        _version!,
                                                      ),
                                                textAlign: TextAlign.center,
                                                style: GoogleFonts.inter(
                                                  fontSize: 11,
                                                  letterSpacing: 0.2,
                                                  color: glass.ink2,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LoginHeroLayout {
  final double sheetTop;
  final Offset discCenter;
  final double scale;
  final double labelTop;

  const _LoginHeroLayout({
    required this.sheetTop,
    required this.discCenter,
    required this.scale,
    required this.labelTop,
  });

  factory _LoginHeroLayout.of(
    Size screen,
    EdgeInsets padding,
    bool isLandscape,
  ) {
    final heroHeight = (screen.height * 0.34).clamp(
      isLandscape ? 150.0 : 210.0,
      300.0,
    );
    final sheetTop = heroHeight - 28;
    final available = sheetTop - padding.top;
    final scale = (available / 205).clamp(0.45, 0.8);
    final ring = 71.5 * scale;
    final content = ring * 2 + 14 * scale + 15 * scale / 0.8;
    final top = padding.top + (available - content) / 2;
    final centerY = top + ring;
    return _LoginHeroLayout(
      sheetTop: sheetTop,
      discCenter: Offset(screen.width / 2, centerY),
      scale: scale,
      labelTop: centerY + ring + 14 * scale,
    );
  }
}

class _LoginBackdropPainter extends CustomPainter {
  final Offset glow;
  final double glowScale;

  const _LoginBackdropPainter({required this.glow, required this.glowScale});

  static const base = Color(0xFF00284F);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = base);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          const [
            Color.fromRGBO(0, 58, 110, 0.95),
            Color.fromRGBO(0, 40, 79, 0),
            Color.fromRGBO(0, 15, 33, 0.9),
          ],
          const [0, 0.46, 1],
        ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          glow,
          216 * glowScale,
          const [
            Color.fromRGBO(74, 112, 153, 0.30),
            Color.fromRGBO(74, 112, 153, 0.10),
            Color.fromRGBO(74, 112, 153, 0),
          ],
          const [0, 122 / 216, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _LoginBackdropPainter oldDelegate) =>
      oldDelegate.glow != glow || oldDelegate.glowScale != glowScale;
}

class _LoginRingPainter extends CustomPainter {
  final Offset center;
  final double scale;

  /// 0 = warna splash (di atas navy), 1 = versi gelap untuk wallpaper terang.
  final double day;

  const _LoginRingPainter({
    required this.center,
    required this.scale,
    this.day = 0,
  });

  static const _arcLit = [
    Color(0xFF4A7099),
    Color(0xFF577BA1),
    Color(0xFF6386AA),
    Color(0xFF7090B2),
    Color(0xFF7D9BBB),
    Color(0xFF8AA6C3),
    Color(0xFF96B1CC),
    Color(0xFFA3BCD4),
    Color(0xFFB0C7DD),
    Color(0xFFBDD1E5),
    Color(0xFFC9DCEE),
    Color(0xFFD6E7F6),
  ];
  static const _arcInk = Color(0xFF00284F);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    final rect = Rect.fromCircle(center: Offset.zero, radius: 71.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.butt;
    for (var k = 0; k < 12; k++) {
      paint.color = Color.lerp(_arcLit[k], _arcInk, 0.35 * day)!;
      canvas.drawArc(
        rect,
        (-87 + k * 30) * math.pi / 180,
        24 * math.pi / 180,
        false,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LoginRingPainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.scale != scale ||
      oldDelegate.day != day;
}

class _LoginButton extends StatefulWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  const _LoginButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  State<_LoginButton> createState() => _LoginButtonState();
}

class _LoginButtonState extends State<_LoginButton> {
  static const _pressedColor = Color(0xFF0A52B0);

  final _states = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStates);
  }

  @override
  void dispose() {
    _states.removeListener(_onStates);
    _states.dispose();
    super.dispose();
  }

  void _onStates() {
    final pressed = _states.value.contains(WidgetState.pressed);
    if (pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final shadow = _pressed
        ? const [
            BoxShadow(
              color: Color.fromRGBO(11, 95, 204, 0.24),
              offset: Offset(0, 2),
              blurRadius: 6,
            ),
            BoxShadow(
              color: Color.fromRGBO(0, 26, 54, 0.14),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
          ]
        : const [
            BoxShadow(
              color: Color.fromRGBO(11, 95, 204, 0.28),
              offset: Offset(0, 6),
              blurRadius: 16,
            ),
            BoxShadow(
              color: Color.fromRGBO(0, 26, 54, 0.14),
              offset: Offset(0, 1),
              blurRadius: 2,
            ),
          ];

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: shadow,
        ),
        child: ElevatedButton(
          statesController: _states,
          onPressed: widget.isLoading ? null : widget.onPressed,
          style:
              ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                disabledBackgroundColor: AppColors.primary,
                disabledForegroundColor: AppColors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ).copyWith(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.pressed)
                      ? _pressedColor
                      : AppColors.primary,
                ),
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
              ),
          child: widget.isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : Text(widget.label),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final glass = AppGlass.of(context);
    final dark = glass.isDark;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dark
              ? AppColors.error.withValues(alpha: 0.14)
              : const Color(0xFFFDEDED),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.error.withValues(alpha: dark ? 0.38 : 0.24),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: dark ? glass.chipInk(AppColors.error) : AppColors.error,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                  color: dark
                      ? glass.chipInk(AppColors.error)
                      : Colors.red.shade800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
