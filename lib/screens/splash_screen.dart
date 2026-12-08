import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

Color _a(Color c, double opacity) => c.withAlpha((opacity * 255).round());

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _pulse;

  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _featureFade;
  late final Animation<double> _progress;
  late final Animation<double> _breath;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    // Respect the phone's "remove animations" accessibility setting.
    final reduceMotion = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;

    _intro = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: reduceMotion ? 400 : 2400),
    );

    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (!reduceMotion) _pulse.repeat(reverse: true);

    _breath = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);

    _logoFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.50, curve: Curves.easeOutBack),
      ),
    );
    _textFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.30, 0.65, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(_textFade);
    _featureFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.55, 0.85, curve: Curves.easeOut),
    );
    _progress = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.05, 1.0, curve: Curves.easeInOut),
    );

    _run();
  }

  Future<void> _run() async {
    // Animation and start-up work run together, so the splash is never
    // longer than it needs to be.
    await Future.wait<void>([_intro.forward(), _warmUp()]);
    await Future.delayed(const Duration(milliseconds: 250));
    _go();
  }

  /// Put any start-up work here (e.g. loading saved settings).
  Future<void> _warmUp() async {}

  void _go() {
    if (_navigated || !mounted) return;
    _navigated = true;
    _pulse.stop();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottom =
        Color.lerp(AppColors.deep, Colors.black, 0.35) ?? AppColors.deep;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.deep,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _go, // tap anywhere to skip
          child: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.deep, bottom],
              ),
            ),
            child: Stack(
              children: [
                _ring(top: -120, right: -120, size: 320, opacity: 0.05),
                _ring(bottom: -160, left: -140, size: 380, opacity: 0.045),
                _ring(bottom: 120, left: 28, size: 110, opacity: 0.05),
                _ring(top: 140, left: -30, size: 90, opacity: 0.04),
                Center(child: _center()),
                SafeArea(child: _bottom()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _center() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: _logoFade,
          child: ScaleTransition(
            scale: _logoScale,
            child: AnimatedBuilder(
              animation: _breath,
              builder: (_, child) => Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.gold, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: _a(AppColors.gold, 0.18 + 0.22 * _breath.value),
                      blurRadius: 28 + 22 * _breath.value,
                      spreadRadius: 2 + 6 * _breath.value,
                    ),
                  ],
                ),
                child: child,
              ),
              child: Icon(
                Icons.agriculture_rounded,
                size: 62,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
        FadeTransition(
          opacity: _textFade,
          child: SlideTransition(
            position: _textSlide,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Text(
                    'KrishiMitra',
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'आपका खेती का साथी',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _a(AppColors.gold, 0.95),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Crop help, prices and weather in one place',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.35,
                      color: _a(Colors.white, 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bottom() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 0, 40, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _featureFade,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: const [
                  _Feature(
                    icon: Icons.document_scanner_rounded,
                    label: 'Crop check',
                  ),
                  _Feature(
                    icon: Icons.storefront_rounded,
                    label: 'Mandi prices',
                  ),
                  _Feature(
                    icon: Icons.cloud_rounded,
                    label: 'Weather',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            AnimatedBuilder(
              animation: _progress,
              builder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _progress.value,
                  minHeight: 4,
                  backgroundColor: _a(Colors.white, 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Getting things ready…',
              style: TextStyle(
                fontSize: 12.5,
                color: _a(Colors.white, 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double size,
    required double opacity,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (_, __) => Transform.scale(
          scale: 1 + 0.05 * _breath.value,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _a(Colors.white, opacity),
              border: Border.all(
                color: _a(Colors.white, opacity * 2),
                width: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Feature({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _a(Colors.white, 0.10),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _a(Colors.white, 0.14)),
          ),
          child: Icon(icon, size: 22, color: Colors.white),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _a(Colors.white, 0.8),
          ),
        ),
      ],
    );
  }
}