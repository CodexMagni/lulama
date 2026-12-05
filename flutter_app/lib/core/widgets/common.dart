import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/settings_repository.dart';
import '../theme/icons.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'editorial.dart';
import 'glass.dart';

/// Uppercase 11 px section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(22, 22, 22, 12)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          children: [
            Expanded(child: Semantics(header: true, child: Text(text.toUpperCase(), style: T.label()))),
            ?trailing,
          ],
        ),
      );
}

/// Top bar: glass button left, centred label, optional glass button right.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    this.title,
    this.leadingIcon = LI.back,
    this.onLeading,
    this.leadingLabel = 'Back',
    this.trailing,
  });

  final String? title;
  final IconData leadingIcon;
  final VoidCallback? onLeading;
  final String leadingLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: SizedBox(
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 64),
                  child: Text(title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.body(17, weight: FontWeight.w600),
                      semanticsLabel: title),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: GlassButton(
                  icon: leadingIcon,
                  label: leadingLabel,
                  onTap: onLeading ?? () => Navigator.of(context).maybePop(),
                ),
              ),
              if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing),
            ],
          ),
        ),
      );
}

/// Honest empty state with up to two actions.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = LI.music,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The icon rests in a small radiant orb (skin colours), so an empty
            // screen still feels designed rather than broken.
            RadiantOrb(size: 76, child: Icon(icon, size: 30, color: Colors.white)),
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, style: T.display(26, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: T.body(14, color: LulamaTokens.text2, height: 1.4)),
            const SizedBox(height: 22),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                if (primaryLabel != null) LimePill(label: primaryLabel!, onTap: onPrimary, height: 48),
                if (secondaryLabel != null) GlassPill(label: secondaryLabel!, onTap: onSecondary, height: 48),
              ],
            ),
          ],
        ),
      );
}

/// Small floating confirmation at the bottom of the screen.
void showToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: T.body(14, weight: FontWeight.w500, color: LulamaTokens.midnight)),
      backgroundColor: Colors.white,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(22, 0, 22, 120),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      duration: const Duration(milliseconds: 1800),
    ));
}

/// Bottom sheet shell matching the frosted drawer look.
Future<R?> showLulamaSheet<R>(BuildContext context, {required Widget Function(BuildContext) builder}) =>
    showModalBottomSheet<R>(
      context: context,
      // Open above the whole app. On a tab's own navigator the sheet sits
      // under the floating mini player + nav, which then cover its bottom.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final tone = ref.watch(skinProvider.select((s) => s.tone));
          return Container(
            decoration: BoxDecoration(
              color: Color.alphaBlend(Colors.white.withValues(alpha: 0.07), tone),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(LulamaTokens.radiusSheet)),
              border: const Border(top: BorderSide(color: LulamaTokens.glassStroke)),
            ),
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(9))),
                  // Own Material, so tap ripples show above the sheet's fill.
                  Flexible(child: Material(type: MaterialType.transparency, child: builder(ctx))),
                ],
              ),
            ),
          );
        },
      ),
    );

/// One row in an action sheet.
class SheetAction extends StatelessWidget {
  const SheetAction({super.key, required this.icon, required this.label, required this.onTap, this.destructive = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) => ListTile(
        minTileHeight: 52,
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        leading: Icon(icon, color: destructive ? LulamaTokens.salmon : Colors.white, size: 22),
        title: Text(label, style: T.body(16, color: destructive ? LulamaTokens.salmon : Colors.white)),
        onTap: onTap,
      );
}

/// Text input dialog (playlist name, design code, lyric line…).
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String hint = '',
  String action = 'Save',
  int? maxLength,
  int maxLines = 1,
}) {
  final c = TextEditingController(text: initial);
  return showLulamaSheet<String>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: T.display(22)),
          const SizedBox(height: 16),
          GlassField(controller: c, hint: hint, maxLength: maxLength, maxLines: maxLines, autofocus: true),
          const SizedBox(height: 18),
          Consumer(
            builder: (ctx, ref, _) => LimePill(
              label: action,
              expand: true,
              onTap: () => Navigator.of(ctx).pop(c.text),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Glass text field (54 px, radius 999).
class GlassField extends StatelessWidget {
  const GlassField({
    super.key,
    required this.controller,
    this.hint = '',
    this.maxLength,
    this.maxLines = 1,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.prefix,
    this.suffix,
    this.focusNode,
    this.errorColor = false,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String hint;
  final int? maxLength;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? prefix;
  final Widget? suffix;
  final FocusNode? focusNode;
  final bool errorColor;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: EdgeInsets.only(left: prefix == null ? 24 : 8, right: suffix == null ? 24 : 6),
        decoration: BoxDecoration(
          color: const Color(0x1AFFFFFF),
          borderRadius: BorderRadius.circular(maxLines > 1 ? 24 : 999),
          border: Border.all(color: errorColor ? LulamaTokens.salmon : const Color(0x4DFFFFFF)),
        ),
        child: Row(
          children: [
            ?prefix,
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                maxLines: maxLines,
                minLines: 1,
                maxLength: maxLength,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textInputAction: textInputAction,
                cursorColor: Colors.white,
                style: T.body(17),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: T.body(17, color: LulamaTokens.text3),
                  border: InputBorder.none,
                  counterText: '',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            ?suffix,
          ],
        ),
      );
}
