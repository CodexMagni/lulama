import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/theme/aura.dart';
import '../../core/logic/validators.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/lulama_logo.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Identity Studio (7.16): app name ≤ 15, page image, icon, greeting name.
class IdentityStudioScreen extends ConsumerStatefulWidget {
  const IdentityStudioScreen({super.key});
  @override
  ConsumerState<IdentityStudioScreen> createState() => _IdentityStudioScreenState();
}

class _IdentityStudioScreenState extends ConsumerState<IdentityStudioScreen> {
  late final TextEditingController _name;
  late final TextEditingController _user;
  late AppIconChoice _icon;
  String? _image;
  late double _dim;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _name = TextEditingController(text: s.appName);
    _user = TextEditingController(text: s.userName);
    _icon = s.appIcon;
    _image = s.headerImagePath;
    _dim = s.headerDim;
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
    if (x == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'header_${DateTime.now().millisecondsSinceEpoch}${p.extension(x.path)}');
    await File(x.path).copy(dest);
    setState(() => _image = dest);
  }

  Future<void> _save() async {
    final check = validateAppName(_name.text);
    if (!check.ok) return;
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          appName: check.value,
          userName: _user.text.trim(),
          appIcon: _icon,
          headerImagePath: () => _image,
          headerDim: _dim,
        ));
    final switched = await ref.read(scannerProvider).setLauncherIcon(_icon.name);
    if (!mounted) return;
    showToast(context, switched || _icon == AppIconChoice.person ? 'Saved' : 'Saved · icon applies inside the app');
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final check = validateAppName(_name.text);
    final count = _name.text.trim().length;
    final atMax = count >= appNameMax;

    Widget iconChoice(AppIconChoice c) {
      final selected = c == _icon;
      final (Color bg, Color fg, Color acc) = switch (c) {
        AppIconChoice.black => (LulamaTokens.midnight, Colors.white, skin.accent),
        AppIconChoice.white => (const Color(0xFFF5F5F5), LulamaTokens.midnight, LulamaTokens.midnight),
        AppIconChoice.cobalt => (LulamaTokens.cobalt, Colors.white, Colors.white),
        AppIconChoice.lime => (LulamaTokens.lime, LulamaTokens.midnight, LulamaTokens.midnight),
        AppIconChoice.person => (Colors.black, Colors.white, skin.accent),
      };
      return Pressable(
        onTap: () => setState(() => _icon = c),
        semanticLabel: '${c.name} icon${selected ? ', selected' : ''}',
        child: Container(
          width: 66,
          height: 66,
          padding: const EdgeInsets.all(AuraSpace.xxs),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AuraRadius.medium),
            border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2),
          ),
          child: c == AppIconChoice.person
              ? const Artwork(track: null, radius: 16)
              : Container(
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AuraRadius.medium), border: Border.all(color: Colors.white24)),
                  alignment: Alignment.center,
                  child: LulamaLogo(height: 22, color: fg, accent: acc),
                ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: skin.tone,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Live header preview.
          SizedBox(
            height: 300,
            child: Stack(fit: StackFit.expand, children: [
              Image(image: artProvider(_image, cacheSize: 1000), fit: BoxFit.cover),
              ColoredBox(color: Colors.black.withValues(alpha: _dim)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [skin.glow.withValues(alpha: 0.35), skin.tone.withValues(alpha: 0.2), skin.tone],
                  ),
                ),
              ),
              const SafeArea(child: ScreenHeader(title: 'Identity Studio')),
              Positioned(
                left: 22,
                right: 22,
                bottom: 18,
                child: Row(children: [
                  LulamaLogo(height: 26, accent: skin.accent),
                  const SizedBox(width: AuraSpace.md),
                  Expanded(
                    child: Text(
                      (check.value.isEmpty ? 'LULAMA' : check.value).toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: T.wordmark(19),
                    ),
                  ),
                  GlassPill(label: 'Change page image', height: 44, fontSize: 15, blur: true, onTap: _pickImage),
                ]),
              ),
            ]),
          ),
          if (_image != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, 0),
              child: Row(children: [
                Text('Dim', style: T.body(15, color: Aura.of(context).text2)),
                Expanded(
                  child: Slider(value: _dim, max: 0.8, activeColor: skin.accent, inactiveColor: Colors.white24, onChanged: (v) => setState(() => _dim = v)),
                ),
                TextButton(onPressed: () => setState(() => _image = null), child: Text('Remove', style: T.body(15, color: Aura.of(context).danger))),
              ]),
            ),
          SectionLabel('App name',
              trailing: Text('$count / $appNameMax',
                  style: T.body(14, weight: FontWeight.w600, color: atMax ? Aura.of(context).danger : Aura.of(context).text2))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            child: GlassField(
              controller: _name,
              maxLength: appNameMax,
              hint: 'LULAMA',
              errorColor: !check.ok,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, 0),
            child: Text(check.ok ? 'Up to 15 letters, e.g. Phathutshedzo.' : check.error!,
                style: T.body(14, color: check.ok ? Aura.of(context).text2 : Aura.of(context).danger)),
          ),
          const SectionLabel('App icon'),
          SizedBox(
            height: 70,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              children: [
                for (final c in AppIconChoice.values) Padding(padding: const EdgeInsets.only(right: AuraSpace.sm), child: iconChoice(c)),
              ],
            ),
          ),
          const SectionLabel('Your name in the greeting'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            child: GlassField(controller: _user, hint: 'Your name', maxLength: 24, onChanged: (_) => setState(() {})),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Hi, ', style: T.display(34, weight: FontWeight.w500)),
              TextSpan(
                text: _user.text.trim().isEmpty ? 'there' : _user.text.trim(),
                style: T.display(34, weight: FontWeight.w300, color: Colors.white.withValues(alpha: 0.62)),
              ),
            ])),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.lg, 0),
            child: Text(
              'The new name shows everywhere inside the app. The name under the home-screen icon can only switch between a few '
              'built-in names on Android, and can\'t change on iPhone. On Android the launcher icon switches to the bundled icon you pick; '
              'on iPhone the choice applies inside the app.',
              style: T.body(14, color: Aura.of(context).text2, height: 1.4),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(22, 24, 22, 24 + MediaQuery.paddingOf(context).bottom),
            child: Row(children: [
              Expanded(
                child: GlassPill(
                  label: 'Reset',
                  expand: true,
                  height: 60,
                  fontSize: 16,
                  onTap: () => setState(() {
                    _name.text = 'LULAMA';
                    _icon = AppIconChoice.person;
                    _image = null;
                    _dim = 0.35;
                  }),
                ),
              ),
              const SizedBox(width: AuraSpace.md),
              Expanded(child: LimePill(label: 'Save', expand: true, height: 60, fontSize: 16, onTap: check.ok ? _save : null)),
            ]),
          ),
        ],
      ),
    );
  }
}
