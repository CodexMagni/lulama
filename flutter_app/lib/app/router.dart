import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/album/album_artist_screens.dart';
import '../features/album/album_booklet_screen.dart';
import '../features/album/album_complete_screen.dart';
import '../features/design_gallery/design_gallery_screen.dart';
import '../features/design_studio/design_studio_screen.dart';
import '../features/insights/recap_screen.dart';
import '../features/insights/stats_screen.dart';
import '../features/discover/discover_screen.dart';
import '../features/equaliser/equaliser_screen.dart';
import '../features/home/home_screen.dart';
import '../features/identity_studio/identity_studio_screen.dart';
import '../features/library/folders_screen.dart';
import '../features/library/library_screen.dart';
import '../features/motion_studio/motion_studio_screen.dart';
import '../features/lock_mode/lock_mode_screen.dart';
import '../features/lyrics/lyrics_screen.dart';
import '../features/now_playing/now_playing_screen.dart';
import '../features/onboarding/splash_onboarding.dart';
import '../features/permissions/permissions_screen.dart';
import '../features/settings/about_screen.dart';
import '../features/playlists/playlists_screen.dart';
import '../features/queue/queue_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/settings_section_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/sleep_timer/sleep_timer_screen.dart';
import '../features/voice/voice_screen.dart';
import '../core/theme/motion.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Slide-up modal (Now Playing, Queue, Voice…), 280 ms.
CustomTransitionPage<void> _sheet(Widget child, GoRouterState s) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      // Sheets follow Motion Studio's navigation speed.
      transitionDuration: Motion.prefs.navigation && !Motion.reduced ? Motion.expressive * 0.76 : Duration.zero,
      reverseTransitionDuration: Motion.prefs.navigation && !Motion.reduced ? Motion.standard : Duration.zero,
      transitionsBuilder: (_, a, _, c) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: c,
      ),
    );

CustomTransitionPage<void> _fade(Widget child, GoRouterState s) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: Motion.navigation,
      transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
    );

GoRoute _modal(String path, Widget Function(GoRouterState) b) =>
    GoRoute(path: path, parentNavigatorKey: rootNavigatorKey, pageBuilder: (_, s) => _sheet(b(s), s));

GoRoute _push(String path, Widget Function(GoRouterState) b) =>
    GoRoute(path: path, parentNavigatorKey: rootNavigatorKey, builder: (_, s) => b(s));

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', pageBuilder: (_, s) => _fade(const SplashScreen(), s)),
    GoRoute(path: '/welcome', pageBuilder: (_, s) => _fade(const OnboardingScreen(), s)),
    StatefulShellRoute.indexedStack(
      pageBuilder: (_, s, shell) => _fade(AppShell(shell: shell), s),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/library', builder: (_, s) => LibraryScreen(initialTab: s.uri.queryParameters['tab'])),
        ]),
        StatefulShellBranch(routes: [GoRoute(path: '/playlists', builder: (_, _) => const PlaylistsScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/search', builder: (_, _) => const SearchScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())]),
      ],
    ),
    _modal('/now-playing', (_) => const NowPlayingScreen()),
    _push('/discover', (_) => const DiscoverScreen()),
    _modal('/queue', (_) => const QueueScreen()),
    _modal('/lyrics', (_) => const LyricsScreen()),
    _modal('/voice', (_) => const VoiceScreen()),
    _modal('/sleep', (_) => const SleepTimerScreen()),
    _modal('/sound', (_) => const EqualiserScreen()),
    GoRoute(path: '/lock', parentNavigatorKey: rootNavigatorKey, pageBuilder: (_, s) => _fade(const LockModeScreen(), s)),
    _push('/album/:id', (s) => AlbumScreen(albumId: int.parse(s.pathParameters['id']!))),
    _modal('/album/:id/booklet', (s) => AlbumBookletScreen(albumId: int.parse(s.pathParameters['id']!))),
    GoRoute(
      path: '/album/:id/complete',
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (_, s) => _fade(AlbumCompleteScreen(albumId: int.parse(s.pathParameters['id']!)), s),
    ),
    _push('/artist/:name', (s) => ArtistScreen(name: s.pathParameters['name']!)),
    _push('/playlist/:id', (s) => PlaylistDetailScreen(id: int.parse(s.pathParameters['id']!))),
    _push('/collection/:kind', (s) => CollectionScreen(kind: s.pathParameters['kind']!, name: s.uri.queryParameters['name'])),
    _push('/identity', (_) => const IdentityStudioScreen()),
    _push('/design', (_) => const DesignStudioScreen()),
    _push('/motion', (_) => const MotionStudioScreen()),
    _push('/settings/:section', (s) => SettingsSectionScreen(section: SettingsSection.fromName(s.pathParameters['section']))),
    _push('/permissions', (_) => const PermissionsScreen()),
    _push('/about', (_) => const AboutScreen()),
    _push('/design-gallery', (_) => const DesignGalleryScreen()),
    _push('/stats', (_) => const StatsScreen()),
    _push('/folders', (s) => FoldersScreen(path: s.uri.queryParameters['path'])),
    _push('/recap/:year', (s) => RecapScreen(year: int.tryParse(s.pathParameters['year'] ?? '') ?? DateTime.now().year - 1)),
  ],
);
