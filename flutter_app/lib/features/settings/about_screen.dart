import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../../app/app_info.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/editorial.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/library_repository.dart';
import 'settings_widgets.dart';

/// Settings → About: version, privacy in plain words, feedback and the
/// open-source licences LULAMA is built on.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  Future<void> _feedback(BuildContext context, WidgetRef ref) async {
    final subject = '${AppInfo.name} ${AppInfo.version} (${AppInfo.build}) feedback';
    final opened = await ref.read(scannerProvider).sendEmail(AppInfo.supportEmail, subject);
    if (opened || !context.mounted) return;
    await Clipboard.setData(const ClipboardData(text: AppInfo.supportEmail));
    if (context.mounted) showToast(context, 'No email app found. Address copied: ${AppInfo.supportEmail}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: Alignment.topCenter,
        useArtwork: false,
        fadeStop: 0.35,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AuraSpace.xl),
            children: [
              const ScreenHeader(title: 'About'),
              const SizedBox(height: AuraSpace.xs),
              Center(child: RadiantOrb(size: 96)),
              const SizedBox(height: AuraSpace.md),
              Text(AppInfo.name, textAlign: TextAlign.center, style: T.display(24)),
              const SizedBox(height: AuraSpace.xxs),
              Text(
                'Version ${AppInfo.version} (${AppInfo.build})',
                textAlign: TextAlign.center,
                style: T.body(13, color: LulamaTokens.text2),
              ),
              const SizedBox(height: AuraSpace.xxs),
              Text(AppInfo.tagline, textAlign: TextAlign.center, style: T.body(14, color: LulamaTokens.text2)),
              const SectionLabel('Privacy'),
              const SettingsNote(
                'LULAMA never connects to the internet. No account, no ads, no analytics and no trackers. '
                'Your library, likes, playlists and settings are stored only on this phone, and uninstalling deletes them.\n\n'
                'Voice commands use your phone\'s own speech service, which may work online depending on your phone. '
                'LULAMA only receives the words.',
              ),
              SettingsCard(children: [
                SettingsRow(
                  icon: LI.mail,
                  title: 'Send feedback',
                  subtitle: AppInfo.supportEmail,
                  onTap: () => _feedback(context, ref),
                ),
                SettingsRow(
                  icon: LI.shield,
                  title: 'Permissions',
                  subtitle: 'What LULAMA can use, and why',
                  onTap: () => context.push('/permissions'),
                ),
                SettingsRow(
                  icon: LI.info,
                  title: 'Open-source licences',
                  subtitle: 'The libraries LULAMA is built with',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppInfo.name,
                    applicationVersion: '${AppInfo.version} (${AppInfo.build})',
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
