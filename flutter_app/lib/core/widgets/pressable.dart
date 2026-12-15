import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/motion.dart';

/// Scale-to-0.96 press feedback with a light haptic (5.3).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.scale = 0.96,
    this.haptic = true,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTap;
  final double scale;
  final bool haptic;
  final String? semanticLabel;
  final HitTestBehavior behavior;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    Widget child = GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) Motion.tap();
              widget.onTap!();
            },
      onDoubleTap: widget.onDoubleTap,
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _set(false);
              Motion.thud();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: LulamaTokens.press,
        curve: Curves.easeOut,
        // Android's minimum touch target: labelled pills and links keep
        // their look, but the (opaque) detector above answers to a
        // 48 x 48 dp area around them.
        child: widget.semanticLabel == null ? widget.child : MinTapTarget(child: widget.child),
      ),
    );
    if (widget.semanticLabel != null) {
      // Its own node (never merged into nearby text), with the actions the
      // excluded gesture detector would have offered to TalkBack.
      child = Semantics(
        container: true,
        button: true,
        label: widget.semanticLabel,
        enabled: enabled,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: ExcludeSemantics(child: child),
      );
    }
    return child;
  }
}

/// At least 48 x 48 dp to touch (Android's guideline) without growing what
/// is drawn: the child is centred in a transparent box of that size.
class MinTapTarget extends StatelessWidget {
  const MinTapTarget({super.key, required this.child, this.size = 48});
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        child: Align(widthFactor: 1, heightFactor: 1, child: child),
      );
}
