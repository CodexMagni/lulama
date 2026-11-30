import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// Fades and lifts [child] in, [index] steps after its siblings, the first
/// time the section with [id] appears in this app session. Scrolling it
/// away and back, or rebuilding, never replays it. Instant when motion is
/// reduced or artwork motion is off.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.id, required this.child, this.index = 0});

  final String id;
  final int index;
  final Widget child;

  static final _played = <String>{};

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (Entrance._played.contains(widget.id) || !Motion.artwork) {
      Entrance._played.add(widget.id);
      return;
    }
    Entrance._played.add(widget.id);
    final c = _c = AnimationController(vsync: this, duration: Motion.expressive);
    Future.delayed(Duration(milliseconds: (70 * widget.index * Motion.prefs.style.timeScale).round()), () {
      if (mounted) c.forward();
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    final a = CurvedAnimation(parent: c, curve: Motion.smooth);
    // Opacity + translation only: cheap for the GPU, no relayout.
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
        child: widget.child,
      ),
    );
  }
}
