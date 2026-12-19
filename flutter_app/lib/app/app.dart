import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../audio/effects/sound_controller.dart';
import '../audio/player_controller.dart';
import '../core/atmosphere/aura_controller.dart';
import '../core/skins/skin_config.dart';
import '../core/theme/aura.dart';
import '../core/theme/tokens.dart';
import '../core/widgets/reduce_effects.dart';
import '../core/widgets/ui_scale.dart';
import '../data/repositories/library_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../features/permissions/permissions_screen.dart';
import '../features/widgets/widget_sync.dart';
import 'router.dart';
import '../core/theme/motion.dart';

/// The app theme for a look. Ambient looks paint their own canvas, so the
/// scaffold follows the look (white on Crisp Light); older palettes keep the
/// skin's tone.
ThemeData lulamaTheme(AuraColors aura, SkinConfig skin, {required bool ambient}) {
  final dark = aura.isDark;
  final tone = ambient ? aura.background : skin.tone;
  final base = ThemeData(brightness: dark ? Brightness.dark : Brightness.light, fontFamily: 'Inter', useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: tone,
    colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      surface: tone,
      onSurface: aura.text,
      primary: ambient ? aura.hero : skin.accent,
      onPrimary: ambient ? aura.onHero : skin.onAccent,
      secondary: skin.glow,
    ),
    // Text and icons without their own colour follow the look: white on
    // the dark looks, near-black on Crisp Light.
    textTheme: base.textTheme.apply(bodyColor: aura.text, displayColor: aura.text),
    iconTheme: IconThemeData(color: aura.text),
    splashFactory: InkSparkle.splashFactory,
    dividerColor: aura.hairline,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _MotionPageTransitions(),
    }),
  );
}

class LulamaApp extends ConsumerStatefulWidget {
  const LulamaApp({super.key});
  @override
  ConsumerState<LulamaApp> createState() => _LulamaAppState();
}

class _LulamaAppState extends ConsumerState<LulamaApp> {
  // Decorative animations (vinyl spin, glows) pause while LULAMA is in the
  // background to save battery. Audio is never affected: it runs in the
  // media service, not in widgets.
  late final AppLifecycleListener _life = AppLifecycleListener(
    onStateChange: (s) {
      final fg = s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
      if (fg != _foreground && mounted) setState(() => _foreground = fg);
    },
  );
  bool _foreground = true;
  StreamSubscription<bool>? _power;
  StreamSubscription<bool>? _notifTap;
  StreamSubscription<String>? _playErrors;
  StreamSubscription<int>? _albumDone;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  bool _checkedNotifications = false;
  WidgetSync? _widgets;

  @override
  void initState() {
    super.initState();
    // Start observers that live for the whole session.
    ref.read(playbackObserverProvider);
    final h = ref.read(audioHandlerProvider);
    h.isLiked = (id) => ref.read(libraryProvider).byId[id]?.liked ?? false;
    h.onLikePressed = () => ref.read(playerProvider).likeCurrent();
    h.setUserVolume(ref.read(settingsProvider).volume);
    // Re-apply saved EQ once the player has something loaded.
    h.player.durationStream.where((d) => d != null).take(1).listen((_) => ref.read(soundProvider).apply());
    // Lock Mode on charge (Android, opt-in).
    _power = ref.read(scannerProvider).powerEvents().listen((charging) {
      final s = ref.read(settingsProvider);
      if (charging && s.lockOnCharge && h.current != null) appRouter.push('/lock');
    });
    _askForNotificationsOnce();

    // Tapping the media notification (or lock-screen player) opens LULAMA on
    // the Now Playing screen, unless start-up or that screen is already up.
    _notifTap = AudioService.notificationClicked.where((c) => c).listen((_) {
      if (h.current == null) return;
      final at = appRouter.routerDelegate.currentConfiguration.last.matchedLocation;
      if (at == '/now-playing' || at == '/splash' || at == '/welcome' || at == '/lock') return;
      appRouter.push('/now-playing');
    });

    // Full-album mode: when the record plays to its end, celebrate it.
    _albumDone = h.albumFinished.listen((id) {
      final at = appRouter.routerDelegate.currentConfiguration.last.matchedLocation;
      if (at == '/splash' || at == '/welcome' || at.endsWith('/complete')) return;
      appRouter.push('/album/$id/complete');
    });

    // A song that can't be played is skipped; say so briefly.
    _playErrors = h.playbackErrors.listen((msg) {
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          backgroundColor: ref.read(skinProvider).surface,
          content: Text(msg),
        ));
    });

    // First time music plays each session: if the phone won't show the
    // playback notification, say so and offer to fix it.
    ref.listenManual(playingProvider, (_, next) {
      if (next.value == true && !_checkedNotifications) {
        _checkedNotifications = true;
        unawaited(_warnIfNotificationsOff());
        unawaited(_askToRunInBackgroundOnce());
      }
    });

    // Crossfade + notification button follow Settings live.
    ref.listenManual(settingsProvider.select((s) => (s.crossfadeSeconds, s.notificationExtra, s.normalise)), (_, v) {
      h
        ..crossfadeSeconds = v.$1
        ..notificationExtra = v.$2
        ..refreshControls();
      if (h.normalise != v.$3) h.normalise = v.$3;
    });

    // Home-screen widgets: keep them current and run their button taps.
    // Started after the first frame (plus a moment), so updating the
    // home-screen widgets never competes with drawing the app at launch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) _widgets = WidgetSync(ref)..start();
      });
    });
    WidgetBridge.listen((a) => runWidgetAction(ref, a));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final a = await WidgetBridge.takePendingAction();
      if (a != null && mounted) await runWidgetAction(ref, a);
    });
  }

  Future<void> _warnIfNotificationsOff() async {
    final scanner = ref.read(scannerProvider);
    // Give the one-time prompt (after onboarding) a moment to be answered.
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted || await scanner.notificationsOn()) return;
    _messenger.currentState?.showSnackBar(SnackBar(
      duration: const Duration(seconds: 12),
      behavior: SnackBarBehavior.floating,
      backgroundColor: ref.read(skinProvider).surface,
      content: const Text("Notifications are off for LULAMA, so the player won't show in your notification bar or lock screen."),
      action: SnackBarAction(
        label: 'Turn on',
        textColor: ref.read(skinProvider).accent,
        onPressed: () => fixNotifications(scanner),
      ),
    ));
  }

  /// Android 13+ hides the media notification (and its lock-screen
  /// controls) until the app is allowed to post notifications. Ask once,
  /// after onboarding; never nag if the person says no.
  Future<void> _askForNotificationsOnce() async {
    if (!Platform.isAndroid) return;
    final prefs = ref.read(prefsProvider);
    const key = 'askedNotifications';
    if (prefs.getBool(key) ?? false) return;
    // Wait until onboarding is done so it isn't stacked on the music prompt.
    while (mounted && !ref.read(settingsProvider).onboarded) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (!mounted) return;
    await prefs.setBool(key, true);
    if (await Permission.notification.isGranted) return;
    await Permission.notification.request();
  }

  /// Many phones (Honor, Huawei, Xiaomi, Samsung) kill a swiped-away app,
  /// foreground service and all, unless it is exempt from battery
  /// optimisation. Say so once, the first time music plays; never nag.
  /// (Play doesn't let music players request the exemption directly, so
  /// the button opens the phone's battery list.)
  Future<void> _askToRunInBackgroundOnce() async {
    if (!Platform.isAndroid) return;
    final prefs = ref.read(prefsProvider);
    const key = 'askedBackgroundPlayback';
    if (prefs.getBool(key) ?? false) return;
    await prefs.setBool(key, true);
    final scanner = ref.read(scannerProvider);
    // After the notification check, so the two messages don't overlap.
    await Future<void>.delayed(const Duration(seconds: 16));
    if (!mounted || await scanner.batteryExempt()) return;
    _messenger.currentState?.showSnackBar(SnackBar(
      duration: const Duration(seconds: 12),
      behavior: SnackBarBehavior.floating,
      backgroundColor: ref.read(skinProvider).surface,
      content: const Text('Some phones stop music when the screen is off. To keep it playing, set LULAMA to "Don\'t optimise" in battery settings.'),
      action: SnackBarAction(
        label: 'Open',
        textColor: ref.read(skinProvider).accent,
        onPressed: scanner.openBatterySettings,
      ),
    ));
  }

  @override
  void dispose() {
    _life.dispose();
    _power?.cancel();
    _notifTap?.cancel();
    _playErrors?.cancel();
    _albumDone?.cancel();
    _widgets?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final name = ref.watch(appNameProvider);
    _life; // created on first build
    Motion.prefs = ref.watch(motionPrefsProvider);
    final reduceEffects = ref.watch(reduceEffectsProvider);
    Motion.reduceEffects = reduceEffects;
    final aura = ref.watch(auraColorsProvider);
    final dark = aura.isDark;
    final theme = lulamaTheme(aura, skin, ambient: ref.watch(auraPaletteProvider).ambient);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: MaterialApp.router(
        title: name,
        scaffoldMessengerKey: _messenger,
        debugShowCheckedModeBanner: false,
        theme: theme,
        themeAnimationDuration: LulamaTokens.atmosphere,
        routerConfig: appRouter,
        builder: (context, child) {
          // Clamp very large text so layouts stay usable (1.3× supported).
          final mq = MediaQuery.of(context);
          Motion.systemReduce = mq.disableAnimations;
          return TickerMode(
            enabled: _foreground,
            child: MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3)),
            // Whole-app size (Settings → Display size).
            child: UiScale(
              scale: ref.watch(settingsProvider.select((s) => s.displayScale)),
              child: ReduceEffects(
                reduced: reduceEffects,
                child: AuraScope(
                  colors: ref.watch(auraColorsProvider),
                  reduceMotion: reduceEffects || Motion.reduced,
                  child: child ?? const SizedBox(),
                ),
              ),
            ),
          ),
          );
        },
      ),
    );
  }
}


/// Android's fade-forwards page transition, switched off when Motion Studio's
/// navigation motion is off or motion is reduced.
class _MotionPageTransitions extends PageTransitionsBuilder {
  const _MotionPageTransitions();
  static const _inner = FadeForwardsPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (!Motion.prefs.navigation || Motion.reduced) return child;
    return _inner.buildTransitions(route, context, animation, secondaryAnimation, child);
  }
}
