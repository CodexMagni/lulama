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
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/lulama_logo.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Splash (7.1): the waveform springs up bar by bar and bounces like a live
/// meter, two accent ripples pulse out, the name drops in letter by letter,
/// then everything zooms through into the app. 1.6 s; a tap skips it, and
/// with "reduce motion" on it's a still frame for 0.4 s.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _dance = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _left = false;
  bool _reduce = false;

  Animation<double> _iv(double a, double b, [Curve curve = Curves.linear]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _leave();
    });
    // Bars start bouncing once they've sprung up.
    _c.addListener(() {
      if (!_reduce && _c.value > 0.42 && !_dance.isAnimating) _dance.repeat();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted || _left) return;
    _reduce = MediaQuery.of(context).disableAnimations;
    if (_reduce) {
      _c.value = 0.84; // final resting frame, before the zoom-out
      Future.delayed(const Duration(milliseconds: 400), _leave);
    } else {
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
    _dance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final name = ref.watch(appNameProvider).toUpperCase();
    final exit = _iv(0.84, 1, Curves.easeInCubic);
    return Scaffold(
      backgroundColor: skin.tone,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Stack(fit: StackFit.expand, children: [
          Opacity(opacity: 0.35, child: Image(image: artProvider(null, cacheSize: 48), fit: BoxFit.cover, filterQuality: FilterQuality.low)),
          // The glow breathes in with the bars, then flares on the way out.
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final glow = 0.2 + 0.25 * _iv(0, 0.4, Curves.easeOut).value + 0.3 * exit.value;
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.9,
                    colors: [skin.glow.withValues(alpha: glow.clamp(0, 1)), skin.tone.withValues(alpha: 0.95)],
                  ),
                ),
              );
            },
          ),
          Semantics(
            label: '$name. Loading',
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, child) => Opacity(
                opacity: 1 - exit.value,
                child: Transform.scale(scale: 1 + 0.35 * exit.value, child: child),
              ),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    height: 150,
                    width: 220,
                    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      _Ripple(progress: _iv(0.22, 0.72, Curves.easeOutCubic), color: skin.accent),
                      _Ripple(progress: _iv(0.36, 0.86, Curves.easeOutCubic), color: skin.accent),
                      AnimatedLulamaLogo(
                        grow: _iv(0, 0.45),
                        dance: _reduce ? null : _dance,
                        height: 52,
                        accent: skin.accent,
                      ),
                    ]),
                  ),
                  const SizedBox(height: AuraSpace.sm),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ExcludeSemantics(child: _DropInWord(text: name, progress: _iv(0.32, 0.72), style: T.wordmark(32))),
                    ),
                  ),
                  const SizedBox(height: AuraSpace.md),
                  FadeTransition(
                    opacity: _iv(0.6, 0.8),
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(_iv(0.6, 0.8, Curves.easeOutCubic)),
                      child: ExcludeSemantics(
                        child: Text('YOUR MUSIC · YOUR WAY', style: T.body(14, color: LulamaTokens.text2, tracking: 0.22)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A thin ring that grows out of the logo and fades away.
class _Ripple extends StatelessWidget {
  const _Ripple({required this.progress, required this.color});
  final Animation<double> progress;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progress,
        builder: (_, _) {
          final p = progress.value;
          if (p <= 0 || p >= 1) return const SizedBox.shrink();
          final d = 60 + 200 * p;
          return IgnorePointer(
            child: OverflowBox(
              maxWidth: d,
              maxHeight: d,
              child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.55 * (1 - p)), width: 2.5 - 1.5 * p),
                ),
              ),
            ),
          );
        },
      );
}

/// Letters fall into place one after another with a small overshoot.
class _DropInWord extends StatelessWidget {
  const _DropInWord({required this.text, required this.progress, required this.style});
  final String text;
  final Animation<double> progress;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final chars = text.characters.toList();
    final n = chars.length;
    return AnimatedBuilder(
      animation: progress,
      builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < n; i++)
          Builder(builder: (_) {
            // Each letter gets a 50 % window, starts spread evenly across the rest.
            final start = n == 1 ? 0.0 : i / (n - 1) * 0.5;
            final t = ((progress.value - start) / 0.5).clamp(0.0, 1.0);
            final y = (1 - Curves.easeOutBack.transform(t)) * -22;
            return Opacity(
              opacity: Curves.easeOut.transform(t),
              child: Transform.translate(offset: Offset(0, y), child: Text(chars[i], style: style)),
            );
          }),
      ]),
    );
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
          Text.rich(TextSpan(children: [
            TextSpan(text: 'Hi, ', style: T.display(30, weight: FontWeight.w500)),
            TextSpan(
              text: _name.text.trim().isEmpty ? 'there' : _name.text.trim(),
              style: T.display(30, weight: FontWeight.w300, color: Colors.white.withValues(alpha: 0.62)),
            ),
          ])),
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
                        duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 520),
                        switchInCurve: Curves.easeOutBack,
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
        Text(b, style: T.display(54, weight: FontWeight.w300, color: Colors.white.withValues(alpha: 0.7))),
        if (body.isNotEmpty) ...[
          const SizedBox(height: AuraSpace.md),
          Text(body, style: T.body(19, color: LulamaTokens.text2, height: 1.45)),
        ],
        if (note != null) ...[
          const SizedBox(height: AuraSpace.sm),
          Text(note!, style: T.body(14, color: LulamaTokens.text3)),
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
