import 'package:material_ui/material_ui.dart';

import '../theme/aura.dart';
import '../theme/icons.dart';
import 'aura_components.dart';

/// Shared screen pieces, built on AURA (see aura.dart and
/// aura_components.dart). Older screens use these names; they all draw the
/// Aura look.

/// Small uppercase label above a group of rows.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.lg, AuraSpace.page, AuraSpace.sm)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text.toUpperCase(), style: AuraType.caption.copyWith(color: a.text2, fontWeight: FontWeight.w600, letterSpacing: 1.4)),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Top bar: back (or close) on the left, the title in the middle, an
/// optional action on the right.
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
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs, vertical: AuraSpace.xxs),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 64),
                child: Semantics(
                  header: true,
                  child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.heading.copyWith(color: a.text)),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: AuraIconButton(icon: leadingIcon, label: leadingLabel, onTap: onLeading ?? () => Navigator.of(context).maybePop()),
            ),
            if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing),
          ],
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) => AuraEmptyState(
        icon: icon,
        title: title,
        message: message,
        action: primaryLabel == null && secondaryLabel == null
            ? null
            : Wrap(
                spacing: AuraSpace.sm,
                runSpacing: AuraSpace.sm,
                alignment: WrapAlignment.center,
                children: [
                  if (primaryLabel != null) AuraButton.primary(label: primaryLabel!, onTap: onPrimary),
                  if (secondaryLabel != null) AuraButton.secondary(label: secondaryLabel!, onTap: onSecondary),
                ],
              ),
      );
}

/// Small floating confirmation at the bottom of the screen.
void showToast(BuildContext context, String message) => showAuraToast(context, message);

/// Bottom sheet (Aura raised surface).
Future<R?> showLulamaSheet<R>(BuildContext context, {required Widget Function(BuildContext) builder}) =>
    showAuraSheet<R>(context, builder: builder);

/// One row in an action sheet.
class SheetAction extends StatelessWidget {
  const SheetAction({super.key, required this.icon, required this.label, required this.onTap, this.destructive = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final color = destructive ? a.danger : a.text;
    return ListTile(
      minTileHeight: 52,
      contentPadding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
      leading: Icon(icon, color: color, size: AuraIcon.large),
      title: Text(label, style: AuraType.body.copyWith(color: color)),
      onTap: onTap,
    );
  }
}

/// Text input sheet (playlist name, lyric line…).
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
      padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.md, AuraSpace.page, AuraSpace.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AuraType.title.copyWith(color: Aura.of(ctx).text)),
          const SizedBox(height: AuraSpace.md),
          GlassField(controller: c, hint: hint, maxLength: maxLength, maxLines: maxLines, autofocus: true),
          const SizedBox(height: AuraSpace.md),
          AuraButton.primary(label: action, expand: true, onTap: () => Navigator.of(ctx).pop(c.text)),
        ],
      ),
    ),
  );
}

/// Text field and search bar (Aura card surface, pill shaped).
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
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: AuraIcon.target),
      padding: EdgeInsets.only(left: prefix == null ? AuraSpace.md : AuraSpace.xxs, right: suffix == null ? AuraSpace.md : AuraSpace.xxs),
      decoration: BoxDecoration(
        color: a.card,
        borderRadius: BorderRadius.circular(maxLines > 1 ? AuraRadius.medium : AuraRadius.full),
        border: Border.all(color: errorColor ? a.danger : a.hairline),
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
              cursorColor: a.accent,
              style: AuraType.body.copyWith(color: a.text),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: AuraType.body.copyWith(color: a.text2),
                border: InputBorder.none,
                counterText: '',
                isDense: true,
                // 14 + text + 14 = a 48 dp tall field (Android's touch minimum).
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          ?suffix,
        ],
      ),
    );
  }
}
