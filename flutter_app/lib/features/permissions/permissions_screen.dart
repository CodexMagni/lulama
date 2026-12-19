import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/sources/media_scanner.dart';
import '../../data/repositories/settings_repository.dart';

enum PermState { allowed, notAllowed, blocked }

/// One phone permission, in plain words: what LULAMA does with it and what
/// stops working without it.
class PermItem {
  const PermItem({
    required this.icon,
    required this.title,
    required this.does,
    required this.without,
    required this.status,
    required this.request,
    this.essential = false,
  });
  final IconData icon;
  final String title;
  final String does;
  final String without;
  final Future<PermState> Function() status;

  /// Asks the phone. Returns the new state.
  final Future<PermState> Function() request;
  final bool essential;
}

PermState _fromStatus(PermissionStatus s) => s.isGranted || s.isLimited
    ? PermState.allowed
    : (s.isPermanentlyDenied || s.isRestricted ? PermState.blocked : PermState.notAllowed);

/// Notifications as the phone really applies them: the Android 13+
/// permission AND the phone's own per-app switch / music channel.
Future<PermState> notificationState(MediaScanner scanner) async {
  if (await scanner.notificationsOn()) return PermState.allowed;
  final p = await Permission.notification.status;
  return p.isPermanentlyDenied ? PermState.blocked : PermState.notAllowed;
}

/// Turns notifications on: Android's prompt when it can still ask,
/// otherwise LULAMA's notification settings page.
Future<PermState> fixNotifications(MediaScanner scanner) async {
  final p = await Permission.notification.status;
  if (!p.isGranted && !p.isPermanentlyDenied) await Permission.notification.request();
  if (await scanner.notificationsOn()) return PermState.allowed;
  await scanner.openNotificationSettings();
  return notificationState(scanner);
}

Future<PermState> _music() async {
  // Android 13+ uses "Music and audio"; older phones use storage.
  final audio = await Permission.audio.status;
  final storage = await Permission.storage.status;
  if (audio.isGranted || storage.isGranted) return PermState.allowed;
  return audio.isPermanentlyDenied ? PermState.blocked : PermState.notAllowed;
}

List<PermItem> permItems(WidgetRef ref) => [
      PermItem(
        icon: LI.music,
        title: 'Music and audio',
        does: 'Finds the songs already on your phone and plays them. LULAMA only reads them.',
        without: 'LULAMA has nothing to play.',
        essential: true,
        status: _music,
        request: () async {
          final r = await LibraryNotifier.requestPermission();
          if (r == ScanPermission.granted) {
            await ref.read(libraryProvider.notifier).scan();
            return PermState.allowed;
          }
          return r == ScanPermission.permanentlyDenied ? PermState.blocked : PermState.notAllowed;
        },
      ),
      PermItem(
        icon: LI.bell,
        title: 'Notifications',
        does: 'Shows the player in your notification shade and on the lock screen, so you can pause and skip without opening LULAMA.',
        without: 'Music still plays, but there are no lock-screen or notification controls.',
        status: () => notificationState(ref.read(scannerProvider)),
        request: () => fixNotifications(ref.read(scannerProvider)),
      ),
      PermItem(
        icon: LI.battery,
        title: 'Run in the background',
        does: 'Lets music keep playing with the screen off. Some phones (Honor, Huawei, Xiaomi) stop background apps to save battery. '
            'Opens your phone\'s battery list: choose "All apps", then LULAMA, then "Don\'t optimise".',
        without: 'Your phone may stop the music a few minutes after the screen turns off.',
        status: () async => await ref.read(scannerProvider).batteryExempt() ? PermState.allowed : PermState.notAllowed,
        request: () async {
          final scanner = ref.read(scannerProvider);
          await scanner.openBatterySettings();
          return await scanner.batteryExempt() ? PermState.allowed : PermState.notAllowed;
        },
      ),
      PermItem(
        icon: LI.mic,
        title: 'Microphone',
        does: 'Voice control only. Listens only after you tap the mic, for up to 8 seconds. Your phone\'s own speech recogniser turns it into words.',
        without: 'Voice control is off. Everything else works.',
        status: () async => _fromStatus(await Permission.microphone.status),
        request: () async => _fromStatus(await Permission.microphone.request()),
      ),
    ];

/// Settings → Phone permissions: what each permission is for, its status,
/// and one button to allow it (or open the phone's settings when blocked).
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});
  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> with WidgetsBindingObserver {
  late final List<PermItem> _items = permItems(ref);
  final Map<String, PermState> _state = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the phone's settings: show what changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (!Platform.isAndroid) return;
    for (final i in _items) {
      final st = await i.status();
      if (mounted) setState(() => _state[i.title] = st);
    }
  }

  Future<void> _act(PermItem i) async {
    final st = _state[i.title];
    if (i.icon == LI.bell && st != PermState.allowed) {
      final next = await i.request();
      if (mounted) setState(() => _state[i.title] = next);
      return;
    }
    if (st == PermState.blocked || st == PermState.allowed) {
      await openAppSettings();
      return;
    }
    final next = await i.request();
    if (!mounted) return;
    setState(() => _state[i.title] = next);
    if (next == PermState.blocked) {
      showToast(context, 'Android won\'t ask again. Tap "Open settings" to allow it there.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final allowed = _items.where((i) => _state[i.title] == PermState.allowed).length;
    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: Alignment.topRight,
        useArtwork: false,
        fadeStop: 0.35,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AuraSpace.xl),
            children: [
              const ScreenHeader(title: 'Phone permissions'),
              Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xxs, AuraSpace.lg, 0),
                child: Text(
                  'LULAMA only asks for what it uses, and nothing leaves your phone. '
                  '${_state.length == _items.length ? '$allowed of ${_items.length} allowed.' : ''}',
                  style: T.body(14, color: Aura.of(context).text2, height: 1.4),
                ),
              ),
              const SizedBox(height: AuraSpace.xs),
              for (final i in _items) _PermCard(item: i, state: _state[i.title], onAct: () => _act(i)),
              const SectionLabel('Always on, no prompt'),
              const _InfoRow(icon: LI.play, title: 'Media playback service', text: 'Keeps the song going when you leave the app (Android shows it as a media notification).'),
              const _InfoRow(icon: LI.lock, title: 'Keep screen awake', text: 'Only in Lock Mode, and only if you turn it on.'),
              const SectionLabel('If music stops with the screen off'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                child: Glass(
                  radius: 20,
                  blur: false,
                  padding: const EdgeInsets.all(AuraSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('On Honor and Huawei phones', style: T.body(15, weight: FontWeight.w600)),
                    const SizedBox(height: AuraSpace.xs),
                    Text(
                      '1. Allow "Run in the background" above.\n'
                      '2. Phone Settings → Battery → App launch → LULAMA: turn off "Manage automatically", '
                      'then turn on Auto-launch, Secondary launch and Run in background.',
                      style: T.body(14, color: Aura.of(context).text2, height: 1.45),
                    ),
                    const SizedBox(height: AuraSpace.sm),
                    GlassPill(label: 'Open LULAMA in phone settings', icon: LI.settings, onTap: openAppSettings),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermCard extends ConsumerWidget {
  const _PermCard({required this.item, required this.state, required this.onAct});
  final PermItem item;
  final PermState? state;
  final VoidCallback onAct;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final (label, color) = switch (state) {
      PermState.allowed => ('Allowed', skin.accent),
      PermState.blocked => ('Blocked', Aura.of(context).danger),
      PermState.notAllowed => ('Not allowed', Aura.of(context).text2),
      null => ('Checking…', Aura.of(context).text3),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, 0),
      child: Semantics(
        container: true,
        label: '${item.title}: $label',
        child: Glass(
          radius: 20,
          blur: false,
          padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, AuraSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(item.icon, size: 20, color: Aura.of(context).text),
              const SizedBox(width: AuraSpace.sm),
              Expanded(
                child: Text(item.essential ? '${item.title} · needed' : item.title, style: T.body(16, weight: FontWeight.w600)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.sm, vertical: AuraSpace.xxs),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AuraRadius.full),
                  border: Border.all(color: color.withValues(alpha: 0.7)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (state == PermState.allowed) ...[Icon(LI.check, size: 13, color: color), const SizedBox(width: AuraSpace.xxs)],
                  Text(label, style: T.body(12, weight: FontWeight.w600, color: color)),
                ]),
              ),
            ]),
            const SizedBox(height: AuraSpace.xs),
            Text(item.does, style: T.body(14, height: 1.4)),
            const SizedBox(height: AuraSpace.xxs),
            Text('Without it: ${item.without}', style: T.body(13, color: Aura.of(context).text2, height: 1.4)),
            if (state != null) ...[
              const SizedBox(height: AuraSpace.sm),
              switch (state!) {
                PermState.notAllowed => LimePill(label: 'Allow', height: 40, onTap: onAct),
                PermState.blocked => GlassPill(label: 'Open settings', icon: LI.settings, onTap: onAct),
                PermState.allowed => GlassPill(label: 'Change in phone settings', onTap: onAct),
              },
            ],
          ]),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, 0, AuraSpace.lg, AuraSpace.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: AuraSpace.xxs), child: Icon(icon, size: 18, color: Aura.of(context).text2)),
          const SizedBox(width: AuraSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.body(15, weight: FontWeight.w500)),
              const SizedBox(height: AuraSpace.xxs),
              Text(text, style: T.body(13, color: Aura.of(context).text2, height: 1.4)),
            ]),
          ),
        ]),
      );
}
