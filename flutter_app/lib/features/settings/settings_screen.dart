import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../app/app_info.dart';
import '../../audio/player_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/editorial.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../home/home_controllers.dart';
import '../home/home_sections.dart';
import '../shell/app_shell.dart';
import 'settings_section_screen.dart';
import 'settings_widgets.dart';

/// Settings (7.15): a short hub in Home's style. Profile, quick tools, then
/// categories that show their current value and open their own page.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final songs = ref.watch(libraryProvider.select((l) => l.tracks.length));
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));

    SettingsRow category(SettingsSection section, String summary) => SettingsRow(
          icon: section.icon,
          title: section.title,
          subtitle: summary,
          onTap: () => context.push(section.path),
        );

    return AtmosphereBackground(
      light: const Alignment(-0.2, -1.2),
      useArtwork: false,
      fadeStop: 0.3,
      child: ListView(
        padding: EdgeInsets.only(bottom: shellBottomInset(context, hasMini: hasMini)),
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.md),
              child: const DuoTitle('Settings', 'make it yours', size: 38, oneLine: true),
            ),
          ),
          const _ProfileCard(),
          const SizedBox(height: AuraSpace.sm),
          const _QuickTools(),
          const ShelfTitle('Make it yours'),
          SettingsCard(children: [
            category(SettingsSection.appearance, s.skin.name),
            SettingsRow(
              icon: LI.user,
              title: 'Identity Studio',
              subtitle: '${s.appName} · name, icon and header',
              onTap: () => context.push('/identity'),
            ),
            SettingsRow(
              icon: LI.edit,
              title: 'Greeting lines',
              subtitle: s.pinnedQuote != null ? 'One line pinned' : '${s.customQuotes.length} of your own',
              onTap: () => _showGreetingLines(context),
            ),
          ]),
          const ShelfTitle('Listening'),
          SettingsCard(children: [
            category(
              SettingsSection.playback,
              '${s.crossfadeSeconds == 0 ? 'Crossfade off' : 'Crossfade ${s.crossfadeSeconds} s'} · hold to seek ${s.holdSeekStep} s',
            ),
            category(SettingsSection.lockMode, s.lockKeepAwake ? 'Keeps the screen on' : 'Screen can turn off'),
          ]),
          const ShelfTitle('On your phone'),
          SettingsCard(children: [
            category(
              SettingsSection.notification,
              s.notificationExtra == 'none' ? 'No extra button' : 'Extra button: ${s.notificationExtra}',
            ),
            category(
              SettingsSection.widgets,
              switch (s.widgetStyle) {
                'dark' => 'Dark',
                'light' => 'Light',
                'transparent' => 'Clear',
                'custom' => 'Custom colours',
                _ => 'Artwork colours',
              },
            ),
            SettingsRow(
              icon: LI.shield,
              title: 'Permissions',
              subtitle: 'What LULAMA can use, and why',
              onTap: () => context.push('/permissions'),
            ),
          ]),
          const ShelfTitle('Your music'),
          SettingsCard(children: [
            SettingsRow(
              icon: LI.chart,
              title: 'Listening stats',
              subtitle: 'When you listen, top songs and your yearly recap',
              onTap: () => context.push('/stats'),
            ),
            category(SettingsSection.library, '${fmtCount(songs)} song${songs == 1 ? '' : 's'} · scan and import'),
            category(SettingsSection.backup, 'Export or restore'),
          ]),
          const ShelfTitle('LULAMA'),
          SettingsCard(children: [
            SettingsRow(
              icon: LI.info,
              title: 'About',
              subtitle: 'Version, privacy, feedback and licences',
              onTap: () => context.push('/about'),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.xl, AuraSpace.lg, AuraSpace.xl, AuraSpace.xs),
            child: Text(
              '${AppInfo.name} ${AppInfo.version} · offline, no AI\n'
              'No account, no servers and no analytics. Your music, stats and settings stay on this phone.',
              textAlign: TextAlign.center,
              style: T.body(12.5, color: Aura.of(context).text2, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who's listening: same glow-to-surface card as Home's "Continue listening".
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final (name, image) = ref.watch(settingsProvider.select((s) => (s.userName, s.headerImagePath)));
    final minutes = (ref.watch(monthListenProvider).value?.values.fold<int>(0, (a, b) => a + b) ?? 0) ~/ 60;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LulamaTokens.pagePad),
      child: Pressable(
        onTap: () => context.push('/identity'),
        scale: 0.985,
        semanticLabel: '${name.isEmpty ? 'Add your name' : name}. $minutes minutes this month. Open Identity Studio',
        child: Container(
          padding: const EdgeInsets.all(AuraSpace.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AuraRadius.large),
            gradient: LinearGradient(colors: [skin.glow.withValues(alpha: 0.55), skin.surface]),
            border: Border.all(color: Aura.of(context).hairline),
          ),
          child: Row(children: [
            image != null
                ? ClipOval(child: Image(image: artProvider(image, cacheSize: 160), width: 56, height: 56, fit: BoxFit.cover))
                : const Artwork(track: null, size: 56, circle: true),
            const SizedBox(width: AuraSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  name.isEmpty ? 'Add your name' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(18, weight: FontWeight.w600),
                ),
                const SizedBox(height: AuraSpace.xxs),
                Text('${fmtCount(minutes)} minutes this month', style: T.body(13, color: Aura.of(context).text2)),
              ]),
            ),
            const Icon(LI.forward, color: Colors.white, size: 18),
          ]),
        ),
      ),
    );
  }
}

/// The tools people open most, one tap away (Home's quick-action tiles).
class _QuickTools extends ConsumerWidget {
  const _QuickTools();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    Widget tile(IconData icon, String label, String route) => Expanded(
          child: Pressable(
            onTap: () => context.push(route),
            semanticLabel: label.replaceAll('\n', ' '),
            child: Container(
              height: 84,
              padding: const EdgeInsets.all(AuraSpace.sm),
              decoration: BoxDecoration(
                color: skin.surface,
                borderRadius: BorderRadius.circular(AuraRadius.medium),
                border: Border.all(color: Aura.of(context).hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Icon(icon, size: 18, color: skin.accent),
                Text(label, maxLines: 2, style: T.body(12.5, weight: FontWeight.w500, height: 1.15)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LulamaTokens.pagePad),
      child: Row(children: [
        tile(LI.eq, 'EQ and\nbass', '/sound'),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.moon, 'Sleep\ntimer', '/sleep'),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.mic, 'Voice\ncontrol', '/voice'),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.lock, 'Lock\nMode', '/lock'),
      ]),
    );
  }
}

void _showGreetingLines(BuildContext context) => showLulamaSheet<void>(
      context,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final s = ref.watch(settingsProvider);
        final current = ref.watch(quoteProvider);
        void set(AppSettings Function(AppSettings) f) => ref.read(settingsProvider.notifier).update(f);
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(0, AuraSpace.md, 0, AuraSpace.md),
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: Text('Greeting lines', style: T.display(24))),
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.sm),
              child: Text('60+ lines are built in. Add your own, or pin one to always see it.', style: T.body(14, color: Aura.of(context).text2)),
            ),
            if (current != null)
              SheetAction(
                icon: LI.pin,
                label: s.pinnedQuote == null ? 'Pin "$current"' : 'Unpin "${s.pinnedQuote}"',
                onTap: () {
                  set((x) => x.copyWith(pinnedQuote: () => x.pinnedQuote == null ? current : null));
                  ref.read(quoteProvider.notifier).refresh();
                },
              ),
            SheetAction(
              icon: LI.plus,
              label: 'Add a line',
              onTap: () async {
                final t = await promptText(ctx, title: 'Your line', hint: 'Something that keeps you going', action: 'Add', maxLength: 90);
                if (t != null && t.trim().isNotEmpty) set((x) => x.copyWith(customQuotes: [...x.customQuotes, t.trim()]));
              },
            ),
            SettingsToggle(
              title: 'Good morning / evening above the name',
              value: s.timeGreeting,
              onChanged: (v) => set((x) => x.copyWith(timeGreeting: v)),
            ),
            for (final q in s.customQuotes)
              SettingsRow(
                title: q,
                trailing: IconButton(
                  tooltip: 'Delete line',
                  icon: Icon(LI.trash, color: Aura.of(context).danger),
                  onPressed: () => set((x) => x.copyWith(customQuotes: x.customQuotes.where((c) => c != q).toList())),
                ),
              ),
          ],
        );
      }),
    );
