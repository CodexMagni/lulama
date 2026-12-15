import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/lulama_logo.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Splash: the LULAMA intro. A glass face rises and blinks (0–1.4 s), folds
/// into the Echo Mark with a springy pop (1.4–2.2 s), "lulama" writes
/// itself underneath with its swash (2.2–5.0 s), a light sweeps across it
/// and the tagline settles in (4.5–5.4 s). First launch: 5.4 s; after
/// that the same intro at double speed. A tap skips it; with "reduce
/// motion" it's the finished logo for 0.4 s.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const firstLaunch = Duration(milliseconds: 5400);
  static const returning = Duration(milliseconds: 2700);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;
  bool _left = false;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    // The still frame (reduced motion) leaves on its own timer.
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && !_still) _leave();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AuraMotion.reduced(context)) {
      _still = true;
      _c.value = 1;
      Future.delayed(const Duration(milliseconds: 400), _leave);
    } else {
      _c.duration = ref.read(settingsProvider).onboarded ? SplashScreen.returning : SplashScreen.firstLaunch;
      _c.forward();
    }
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    context.go(ref.read(settingsProvider).onboarded ? '/' : '/welcome');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final name = ref.watch(appNameProvider);
    final own = name.trim().toLowerCase() == 'lulama';
    return Scaffold(
      backgroundColor: a.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Semantics(
          label: '$name. Loading',
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => IntroFrame(t: _c.value, colors: a, name: own ? null : name.toUpperCase()),
            ),
          ),
        ),
      ),
    );
  }
}

/// One frame of the intro at [t] (0–1). [name] replaces the written
/// "lulama" when the app has been given another name.
class IntroFrame extends StatelessWidget {
  const IntroFrame({super.key, required this.t, required this.colors, this.name});
  final double t;
  final AuraColors colors;
  final String? name;

  static const ink = Cubic(0.37, 0, 0.18, 1);

  double _seg(double a, double b, [Curve curve = Curves.linear]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  /// 1.55 → 0.92 → 1.04 → 1, over [p].
  static double popScale(double p) {
    if (p <= 0) return 1.55;
    if (p < 0.4) return 1.55 + (0.92 - 1.55) * Curves.easeOut.transform(p / 0.4);
    if (p < 0.7) return 0.92 + (1.04 - 0.92) * Curves.easeInOut.transform((p - 0.4) / 0.3);
    return 1.04 + (1 - 1.04) * Curves.easeInOut.transform(((p - 0.7) / 0.3).clamp(0, 1));
  }

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final warm = c.warm ?? c.accent;
    // Stage 1: the glass face.
    final rise = _seg(0, 0.19, Curves.easeOutCubic);
    final blink = t < 0.15 || t > 0.185 ? 0.0 : 1 - ((t - 0.1675) / 0.0175).abs();
    final fold = _seg(0.26, 0.37, Curves.easeInCubic);
    // Stage 2: the Echo Mark pops in.
    final pop = _seg(0.26, 0.41);
    final dotP = _seg(0.30, 0.41);
    final dot = dotP < 0.5 ? 1.35 * Curves.easeOut.transform(dotP * 2) : 1.35 - 0.35 * Curves.easeInOut.transform((dotP - 0.5) * 2);
    final beat = _seg(0.33, 0.47);
    // Stage 3: the name writes itself.
    final glide = _seg(0.41, 0.6, Curves.easeOutCubic);
    final letters = _seg(0.41, 0.72, ink);
    final swash = _seg(0.72, 0.93, ink);
    final sheen = _seg(0.83, 0.96);
    final settle = _seg(0.85, 1, Curves.easeOutCubic);

    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.35),
            radius: 1.1,
            colors: [c.tint.withValues(alpha: 0.55 + 0.25 * rise), c.background],
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.8, 0.9),
            radius: 0.8,
            colors: [warm.withValues(alpha: 0.18 * rise), warm.withValues(alpha: 0)],
          ),
        ),
      ),
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(
            dimension: 168,
            child: Stack(alignment: Alignment.center, children: [
              if (fold < 1)
                Opacity(
                  opacity: (rise * (1 - fold)).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, 70 * (1 - rise)),
                    child: Transform.scale(
                      scale: (0.94 + 0.06 * rise) * (1 - 0.82 * fold),
                      child: CustomPaint(
                        key: const ValueKey('intro-face'),
                        size: const Size.square(168),
                        painter: GlassFacePainter(tint: c.tint, ink: c.text, blink: blink),
                      ),
                    ),
                  ),
                ),
              if (pop > 0)
                Opacity(
                  opacity: _seg(0.26, 0.31),
                  child: Transform.translate(
                    offset: Offset(0, 34 * (1 - glide)),
                    child: Transform.scale(
                      scale: popScale(pop),
                      child: CustomPaint(
                        key: const ValueKey('intro-mark'),
                        size: const Size.square(120),
                        painter: EchoMarkPainter(
                          color: c.text,
                          accent: c.accent,
                          dot: dot,
                          bars: [for (var i = 0; i < 3; i++) 1 + 0.5 * math.sin(math.pi * ((beat * 1.3 - i * 0.15).clamp(0.0, 1.0)))],
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: AuraSpace.xs),
          SizedBox(
            width: 260,
            height: 112,
            child: name == null
                ? CustomPaint(
                    key: const ValueKey('intro-script'),
                    painter: LulamaScriptPainter(color: c.text, swashColor: warm, letters: letters, swash: swash, sheen: sheen),
                  )
                : Center(
                    child: Opacity(
                      opacity: letters,
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(name!, maxLines: 1, style: T.wordmark(32))),
                    ),
                  ),
          ),
          const SizedBox(height: AuraSpace.sm),
          Opacity(
            opacity: settle,
            child: Transform.translate(
              offset: Offset(0, 12 * (1 - settle)),
              child: Text('YOUR MUSIC · YOUR WAY', style: T.body(14, color: c.text2, tracking: 0.22)),
            ),
          ),
        ]),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 48 + MediaQuery.paddingOf(context).bottom,
        child: Opacity(
          opacity: settle,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0.06), Colors.white.withValues(alpha: 0.14)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              ),
              child: Text('100% offline player', style: T.body(13, weight: FontWeight.w600, color: c.text)),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Welcome / onboarding (7.2): 3 steps, first launch only.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with SingleTickerProviderStateMixin {
  int _step = 0;
  String? _permissionNote;
  final _name = TextEditingController();
  late final AnimationController _orbit = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

  @override
  void dispose() {
    _orbit.dispose();
    _name.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboarded: true, userName: _name.text.trim().isEmpty ? s.userName : _name.text.trim()));
    context.go('/');
  }

  Future<void> _findMusic() async {
    final p = await LibraryNotifier.requestPermission();
    if (p != ScanPermission.granted) {
      setState(() => _permissionNote = p == ScanPermission.permanentlyDenied
          ? 'Permission is off. Open settings to let LULAMA read your music.'
          : 'LULAMA needs this to find the songs on your phone. Nothing leaves this device.');
      if (p == ScanPermission.permanentlyDenied) await openAppSettings();
      return;
    }
    setState(() {
      _step = 1;
      _permissionNote = null;
    });
    await ref.read(libraryProvider.notifier).scan();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final lib = ref.watch(libraryProvider);
    final covers = <dynamic>[...{for (final a in lib.albums.take(7)) a.cover}];

    final Widget text;
    final Widget action;
    switch (_step) {
      case 0:
        text = _Copy(
          a: 'Your music.',
          b: 'Your way.',
          body: 'LULAMA plays the songs already on your phone, and changes colour with every one. '
              'No account, no internet, nothing leaves your phone.',
          note: _permissionNote ?? 'Next, your phone will ask to let LULAMA read your music files.',
        );
        action = LimePill(label: 'Find my music', expand: true, height: 52, fontSize: 16, onTap: _findMusic);
      case 1:
        text = _Copy(
          a: lib.scanning ? 'Looking for' : 'Found ${fmtCount(lib.tracks.length)}',
          b: lib.scanning ? 'your music…' : 'songs.',
          body: lib.scanning
              ? 'Scanning your phone. Nothing leaves this device.'
              : '${fmtCount(lib.albums.length)} albums · ${fmtCount(lib.artists.length)} artists. '
                  '${lib.tracks.isEmpty ? 'You can import files or scan again later from Settings.' : ''}',
        );
        action = Column(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AuraRadius.small),
            child: LinearProgressIndicator(
              value: lib.scanning ? null : 1,
              minHeight: 4,
              color: skin.accent,
              backgroundColor: Colors.white12,
            ),
          ),
          const SizedBox(height: AuraSpace.lg),
          LimePill(label: 'Continue', expand: true, height: 52, fontSize: 16, onTap: lib.scanning ? null : () => setState(() => _step = 2)),
        ]);
      default:
        text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Copy(a: 'What should', b: 'we call you?', body: ''),
          GlassField(controller: _name, hint: 'Your name', maxLength: 24, onChanged: (_) => setState(() {})),
          const SizedBox(height: AuraSpace.md),
          EditorialText(
            lead: 'Hi, ',
            accent: _name.text.trim().isEmpty ? 'there' : _name.text.trim(),
            style: T.display(30, weight: FontWeight.w500),
          ),
        ]);
        action = LimePill(label: 'Start listening', expand: true, height: 52, fontSize: 16, onTap: _finish);
    }

    return Scaffold(
      backgroundColor: skin.tone,
      resizeToAvoidBottomInset: true,
      body: AtmosphereBackground(
        useArtwork: false,
        fadeStop: 0.6,
        glowOpacity: 0.75,
        child: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: IntrinsicHeight(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, AuraSpace.sm, AuraSpace.lg, 0),
                        child: GlassPill(
                          label: 'Skip',
                          height: 50,
                          blur: true,
                          // Permission can't be skipped (it's explained, not forced): skip
                          // only moves past steps that don't need it.
                          onTap: _step == 0 ? () => setState(() => _step = 2) : _finish,
                        ),
                      ),
                    ),
                    if (MediaQuery.viewInsetsOf(context).bottom == 0)
                      SizedBox(height: math.min(380, c.maxHeight * 0.42), child: _Orbit(controller: _orbit, covers: covers, glow: skin.glow, glow2: skin.glow2)),
                    const Spacer(),
                    // Each step's copy slides up and in; the old one lifts away.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
                      child: AnimatedSwitcher(
                        duration: AuraMotion.of(context, AuraMotion.slow),
                        switchInCurve: AuraMotion.spring,
                        switchOutCurve: Curves.easeIn,
                        layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomLeft, children: [...previous, ?current]),
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: CurvedAnimation(parent: a, curve: const Interval(0, 0.7)),
                          child: SlideTransition(
                            position: Tween(begin: const Offset(0, 0.18), end: Offset.zero).animate(a),
                            child: child,
                          ),
                        ),
                        child: KeyedSubtree(key: ValueKey(_step), child: text),
                      ),
                    ),
                    const SizedBox(height: AuraSpace.lg),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
                      child: Row(children: [
                        for (var i = 0; i < 3; i++)
                          AnimatedContainer(
                            duration: LulamaTokens.ui,
                            margin: const EdgeInsets.only(right: AuraSpace.xs),
                            width: i == _step ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _step ? skin.accent : Colors.white38,
                              borderRadius: BorderRadius.circular(AuraRadius.small),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: AuraSpace.lg),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AuraSpace.xl, 0, AuraSpace.xl, AuraSpace.lg),
                      child: AnimatedSwitcher(
                        duration: MediaQuery.of(context).disableAnimations ? Duration.zero : LulamaTokens.ui,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
                        ),
                        child: KeyedSubtree(key: ValueKey(_step), child: action),
                      ),
                    ),
                  ]),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _Copy extends StatelessWidget {
  const _Copy({required this.a, required this.b, required this.body, this.note});
  final String a;
  final String b;
  final String body;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a, style: T.display(54, weight: FontWeight.w700)),
        EditorialText(accent: b, style: T.display(54, weight: FontWeight.w300)),
        if (body.isNotEmpty) ...[
          const SizedBox(height: AuraSpace.md),
          Text(body, style: T.body(19, color: Aura.of(context).text2, height: 1.45)),
        ],
        if (note != null) ...[
          const SizedBox(height: AuraSpace.sm),
          Text(note!, style: T.body(14, color: Aura.of(context).text3)),
        ],
        const SizedBox(height: AuraSpace.md),
      ]);
}

/// The person art in two thin rings with covers orbiting it.
class _Orbit extends StatelessWidget {
  const _Orbit({required this.controller, required this.covers, required this.glow, required this.glow2});
  final AnimationController controller;
  final List<dynamic> covers;
  final Color glow;
  final Color glow2;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final size = math.min(c.maxWidth, c.maxHeight);
        final r1 = size * 0.46;
        final r2 = size * 0.3;
        final n = math.max(covers.length, 6);
        return Center(
          child: SizedBox.square(
            dimension: size,
            child: AnimatedBuilder(
              animation: controller,
              builder: (_, _) => Stack(alignment: Alignment.center, children: [
                for (final r in [r1, r2])
                  Container(width: r * 2, height: r * 2, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white24))),
                for (var i = 0; i < n; i++)
                  Builder(builder: (_) {
                    final a = controller.value * math.pi * 2 + i * math.pi * 2 / n;
                    final r = i.isEven ? r1 : r2 + 26;
                    final s = 44.0 + (i % 3) * 10;
                    return Transform.translate(
                      offset: Offset(math.cos(a) * r, math.sin(a) * r),
                      child: i < covers.length
                          ? Artwork(track: covers[i], size: s, radius: s * 0.28)
                          // Before any music is found: softly lit tiles in the skin's
                          // two lights, instead of empty outlines.
                          : Container(
                              width: s,
                              height: s,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(s * 0.28),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: i.isEven
                                      ? [glow2.withValues(alpha: 0.9), glow.withValues(alpha: 0.55)]
                                      : [glow.withValues(alpha: 0.75), glow2.withValues(alpha: 0.35)],
                                ),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                                boxShadow: [BoxShadow(color: glow2.withValues(alpha: 0.35), blurRadius: s * 0.5)],
                              ),
                            ),
                    );
                  }),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AuraRadius.large),
                    border: Border.all(color: Colors.white38),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30)],
                  ),
                  child: Artwork(track: null, size: size * 0.32, radius: 32),
                ),
              ]),
            ),
          ),
        );
      });
}
