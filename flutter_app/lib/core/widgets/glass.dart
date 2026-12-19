import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../data/repositories/settings_repository.dart';
import '../skins/skin_config.dart';
import '../theme/icons.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'pressable.dart';
import 'reduce_effects.dart';

/// Liquid glass: a diagonal see-through fill (lighter top-left and
/// bottom-right, clearer in the middle), a 1 px rim that is bright at the
/// top-left and soft at the bottom-right, and a backdrop blur. Blur is only
/// used on small areas (performance); pass `blur: false` for large panels.
/// With Reduce effects on there is no blur.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = LulamaTokens.radiusCard,
    this.blur = true,
    this.sigma = 26,
    this.fill = LulamaTokens.glassFill,
    this.stroke = LulamaTokens.glassStroke,
    this.padding,
    this.highlight = true,
    this.shape = BoxShape.rectangle,
    this.shadow = false,
  });

  final Widget child;
  final double radius;
  final bool blur;
  final double sigma;
  final Color fill;

  /// A soft drop shadow (floating chrome).
  final Color? stroke;
  final EdgeInsetsGeometry? padding;
  final bool shadow;
  final bool highlight;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final circle = shape == BoxShape.circle;
    final a = Aura.of(context);
    final reduce = ReduceEffects.of(context);
    // Without the blur, glass would turn see-through: thicken the fill so
    // text on it keeps its contrast.
    final f = blur && reduce ? Color.alphaBlend(fill, a.isDark ? a.raised.withValues(alpha: 0.85) : a.card.withValues(alpha: 0.9)) : fill;
    final decoration = BoxDecoration(
      shape: shape,
      borderRadius: circle ? null : BorderRadius.circular(radius),
      color: f,
      border: stroke == null || highlight ? null : Border.all(color: stroke!, width: 1),
      gradient: highlight ? liquidFill(f, light: !a.isDark) : null,
    );
    Widget content = DecoratedBox(
      decoration: decoration,
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
    if (highlight && stroke != null) {
      content = CustomPaint(
        foregroundPainter: SpecularRimPainter(radius: circle ? null : radius, brightColor: a.rimBright, softColor: a.rimSoft),
        child: content,
      );
    }
    // "Reduce effects": the same panel without the costly backdrop blur.
    if (blur && !reduce) {
      content = BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: content);
      content = circle ? ClipOval(child: content) : ClipRRect(borderRadius: BorderRadius.circular(radius), child: content);
    }
    if (shadow) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          shape: shape,
          borderRadius: circle ? null : BorderRadius.circular(radius),
          boxShadow: a.chromeShadow,
        ),
        child: content,
      );
    }
    return content;
  }
}

/// The liquid-glass fill over [fill]: white 20 % → 7 % → 13 % on a
/// diagonal (dark), or a brighter 86 / 68 / 78 % sheen on light glass.
LinearGradient liquidFill(Color fill, {bool light = false}) {
  final (a, b, c) = light ? (0.30, 0.0, 0.16) : (0.20, 0.07, 0.13);
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.alphaBlend(Colors.white.withValues(alpha: a), fill),
      Color.alphaBlend(Colors.white.withValues(alpha: b), fill),
      Color.alphaBlend(Colors.white.withValues(alpha: c), fill),
    ],
    stops: const [0, 0.5, 1],
  );
}

/// A 1 px rim, bright at the top-left (white 45 %) fading to soft at the
/// bottom-right (white 10 %), like light on the edge of curved glass.
/// [radius] null: a circle.
class SpecularRimPainter extends CustomPainter {
  const SpecularRimPainter({this.radius, this.bright = 0.45, this.soft = 0.10, this.brightColor, this.softColor});
  final double? radius;
  final double bright;
  final double soft;

  /// Explicit rim colours (light glass uses a white edge and a faint dark
  /// outer line so it lifts off a white page).
  final Color? brightColor;
  final Color? softColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: brightColor != null && softColor != null
            ? [brightColor!, Color.lerp(brightColor, softColor, 0.6)!, softColor!]
            : [Colors.white.withValues(alpha: bright), Colors.white.withValues(alpha: (bright + soft) / 2.6), Colors.white.withValues(alpha: soft)],
        stops: const [0, 0.45, 1],
      ).createShader(rect);
    final r = radius;
    if (r == null) {
      canvas.drawOval(rect, paint);
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)), paint);
    }
  }

  @override
  bool shouldRepaint(SpecularRimPainter old) =>
      old.radius != radius || old.bright != bright || old.soft != soft || old.brightColor != brightColor || old.softColor != softColor;
}

/// Round glass icon button (44 px in headers, 64–92 px for player controls).
class GlassButton extends ConsumerWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.label,
    this.size = 44,
    this.iconSize,
    this.active = false,
    this.blur = true,
    this.onLongPress,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String label;
  final double size;
  final double? iconSize;
  final bool active;
  final bool blur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final ink = Aura.of(context).text;
    final solid = skin.buttons == ButtonStyleKind.solid;
    final Widget face;
    if (active) {
      face = Container(
        decoration: BoxDecoration(shape: BoxShape.circle, color: skin.accent),
        child: Icon(icon, size: iconSize ?? size * 0.42, color: skin.onAccent),
      );
    } else if (solid) {
      face = Container(
        decoration: BoxDecoration(shape: BoxShape.circle, color: skin.surface),
        child: Icon(icon, size: iconSize ?? size * 0.42, color: ink),
      );
    } else {
      face = Glass(
        shape: BoxShape.circle,
        blur: blur,
        fill: Aura.of(context).chromeFill,
        child: Center(child: Icon(icon, size: iconSize ?? size * 0.42, color: ink)),
      );
    }
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: label,
      child: SizedBox.square(dimension: size < 48 ? 48 : size, child: Center(child: SizedBox.square(dimension: size, child: face))),
    );
  }
}

/// Primary action: lime fill, midnight text (5.1 rule).
class LimePill extends ConsumerWidget {
  const LimePill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 46,
    this.expand = false,
    this.fontSize = 15,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final bool expand;
  final double fontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final fill = a.primary, fg = a.onPrimary, halo = a.warm ?? a.accent;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.5 : 1,
        duration: LulamaTokens.ui,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          // A gentle top-lit sheen and a low glow in its own colour: reads as
          // the one lit thing on the screen. Text contrast is checked on the
          // flat accent; the sheen only lightens the top edge slightly.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AuraRadius.full),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(fill, Colors.white, 0.14)!, fill],
            ),
            boxShadow: onTap == null || ReduceEffects.of(context)
                ? null
                : [BoxShadow(color: halo.withValues(alpha: 0.32), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: fontSize + 2, color: fg), const SizedBox(width: AuraSpace.sm)],
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(fontSize, weight: FontWeight.w600, color: fg)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary action / chip: glass, or lime when [selected].
class GlassPill extends ConsumerWidget {
  const GlassPill({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.height = 38,
    this.fontSize = 14,
    this.expand = false,
    this.leading,
    this.blur = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final IconData? icon;
  final double height;
  final double fontSize;
  final bool expand;
  final Widget? leading;
  final bool blur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final fg = selected ? a.onPrimary : a.text;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: AuraSpace.sm)],
        if (icon != null) ...[Icon(icon, size: fontSize + 3, color: fg), const SizedBox(width: AuraSpace.xs)],
        Flexible(
          // Pills that share a row (expand) shrink their words to fit rather
          // than cutting them off on small phones.
          child: expand
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: T.body(fontSize, weight: selected ? FontWeight.w600 : FontWeight.w400, color: fg)),
                )
              : Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(fontSize, weight: selected ? FontWeight.w600 : FontWeight.w400, color: fg)),
        ),
      ],
    );
    return Pressable(
      onTap: onTap,
      semanticLabel: '$label${selected ? ', selected' : ''}',
      child: SizedBox(
        height: height,
        width: expand ? double.infinity : null,
        child: AnimatedSwitcher(
          duration: LulamaTokens.ui,
          child: selected
              ? Container(
                  key: const ValueKey(true),
                  // AnimatedSwitcher loosens constraints: pin the height explicitly.
                  height: height,
                  padding: EdgeInsets.symmetric(horizontal: expand ? AuraSpace.sm : AuraSpace.lg),
                  decoration: BoxDecoration(
                    color: a.primary,
                    borderRadius: BorderRadius.circular(AuraRadius.full),
                    boxShadow: a.warm == null ? null : [BoxShadow(color: a.warm!.withValues(alpha: 0.25), blurRadius: 14)],
                  ),
                  child: content,
                )
              : SizedBox(
                  key: const ValueKey(false),
                  height: height,
                  child: Glass(
                    radius: 999,
                    blur: blur,
                    highlight: false,
                    fill: a.isDark ? const Color(0x1AFFFFFF) : const Color(0x0F000000),
                    stroke: a.isDark ? const Color(0x40FFFFFF) : const Color(0x1F000000),
                    padding: EdgeInsets.symmetric(horizontal: expand ? AuraSpace.sm : AuraSpace.lg),
                    child: content,
                  ),
                ),
        ),
      ),
    );
  }
}

/// On/off switch: lime track when on, midnight knob.
class GlassSwitch extends ConsumerWidget {
  const GlassSwitch({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    // On: the palette's main colour (white in Monochrome) with its ink as
    // the knob, so the switch never shows a colour the palette doesn't have.
    final on = a.primary;
    return Semantics(
      toggled: value,
      label: label,
      child: Pressable(
        onTap: () => onChanged(!value),
        // The 50 x 30 switch answers to a 48 dp area around it.
        child: MinTapTarget(
          child: AnimatedContainer(
            duration: LulamaTokens.ui,
            curve: LulamaTokens.ease,
            width: 50,
            height: 30,
            padding: const EdgeInsets.all(AuraSpace.xxs),
            decoration: BoxDecoration(
              color: value ? on : (a.isDark ? const Color(0x26FFFFFF) : const Color(0x1F000000)),
              borderRadius: BorderRadius.circular(AuraRadius.full),
              border: Border.all(color: value ? on : (a.isDark ? LulamaTokens.glassStroke : Colors.transparent)),
            ),
            child: AnimatedAlign(
              duration: LulamaTokens.ui,
              curve: LulamaTokens.ease,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 23,
                height: 23,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? a.onPrimary : Colors.white,
                  boxShadow: a.isDark ? null : const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// A round frosted glass button (the reference's Back, Star, More, Info):
/// [size] is what is drawn; it always answers to a 48 dp area.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 40,
    this.iconSize,
    this.color,
    this.fill,
    this.tooltip,
    this.blur = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double? iconSize;

  /// Icon colour (white over artwork; the look's text colour elsewhere).
  final Color? color;
  final Color? fill;
  final String? tooltip;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    Widget b = Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox.square(
        dimension: size < AuraIcon.target ? AuraIcon.target : size,
        child: Center(
          child: SizedBox.square(
            dimension: size,
            child: Glass(
              shape: BoxShape.circle,
              blur: blur,
              sigma: 28,
              fill: fill ?? a.chromeFill,
              child: Center(child: Icon(icon, size: iconSize ?? size * 0.45, color: color ?? a.text)),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) b = Tooltip(message: tooltip!, excludeFromSemantics: true, child: b);
    return b;
  }
}

/// One frosted capsule holding a few icon buttons with hairline dividers
/// between them (the reference's "Share | •••" pill).
class GlassActionCapsule extends StatelessWidget {
  const GlassActionCapsule({super.key, required this.actions, this.color, this.fill, this.height = 40});
  final List<(IconData, String, VoidCallback)> actions;
  final Color? color;
  final Color? fill;
  final double height;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final ink = color ?? a.text;
    final n = actions.length;
    // The glass is [height] tall; the buttons on it answer to 48 dp.
    return SizedBox(
      height: AuraIcon.target,
      width: n * AuraIcon.target + (n - 1),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          left: 0,
          right: 0,
          top: (AuraIcon.target - height) / 2,
          height: height,
          child: Glass(radius: AuraRadius.full, sigma: 28, fill: fill ?? a.chromeFill, child: const SizedBox.expand()),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, (icon, label, onTap)) in actions.indexed) ...[
            if (i > 0) Container(width: 1, height: height * 0.45, color: ink.withValues(alpha: 0.22)),
            Pressable(
              onTap: onTap,
              semanticLabel: label,
              child: SizedBox(width: AuraIcon.target, height: AuraIcon.target, child: Icon(icon, size: 19, color: ink)),
            ),
          ],
        ]),
      ]),
    );
  }
}

/// The big solid circular play button: white with a dark glyph on Ambient
/// Glass, red with a white glyph on Crisp Light. [playing] shows pause.
class HeroPlayButton extends StatelessWidget {
  const HeroPlayButton({super.key, required this.onTap, this.playing = false, this.size = 62, this.label, this.onLongPress, this.color, this.iconColor});
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool playing;
  final double size;
  final String? label;
  final Color? color;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final fill = color ?? a.hero;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: label ?? (playing ? 'Pause' : 'Play'),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          boxShadow: ReduceEffects.of(context)
              ? null
              : [BoxShadow(color: (a.isDark ? Colors.black : fill).withValues(alpha: a.isDark ? 0.30 : 0.28), blurRadius: 22, offset: const Offset(0, 8))],
        ),
        child: AnimatedSwitcher(
          duration: AuraMotion.of(context, AuraMotion.fast),
          transitionBuilder: (c, an) => ScaleTransition(scale: an, child: c),
          child: Padding(
            key: ValueKey(playing),
            // The play triangle sits a touch right of centre, optically.
            padding: EdgeInsets.only(left: playing ? 0 : size * 0.05),
            child: Icon(playing ? LI.pause : LI.play, size: size * 0.42, color: iconColor ?? a.onHero),
          ),
        ),
      ),
    );
  }
}
