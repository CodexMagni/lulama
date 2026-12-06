import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../utils/duration_format.dart';

enum ProgressBarStyle { line, glass }

/// Linear seek bar. `line` = thin track + lime fill + knob (lock tile,
/// capsule player); `glass` = frosted bar with a lime edge (landscape,
/// cinematic) with times inside.
class SeekBar extends StatefulWidget {
  const SeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.accent,
    this.style = ProgressBarStyle.line,
    this.showTimes = true,
    this.remainingTime = false,
    this.enabled = true,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final Color accent;
  final ProgressBarStyle style;
  final bool showTimes;
  final bool remainingTime;
  final bool enabled;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _drag;

  double get _progress {
    final d = widget.duration.inMilliseconds;
    if (d <= 0) return 0;
    return (widget.position.inMilliseconds / d).clamp(0.0, 1.0);
  }

  void _set(double dx, double width) => setState(() => _drag = (dx / width).clamp(0.0, 1.0));

  void _commit() {
    if (_drag != null) widget.onSeek(widget.duration * _drag!);
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final f = _drag ?? _progress;
    final pos = widget.duration * f;
    final left = fmtDuration(pos);
    final right = widget.remainingTime ? '−${fmtDuration(widget.duration - pos)}' : fmtDuration(widget.duration);
    return Semantics(
      slider: true,
      label: 'Seek',
      value: left,
      increasedValue: fmtDuration(pos + const Duration(seconds: 10)),
      decreasedValue: fmtDuration(pos - const Duration(seconds: 10) < Duration.zero ? Duration.zero : pos - const Duration(seconds: 10)),
      onIncrease: widget.enabled ? () => widget.onSeek(widget.position + const Duration(seconds: 10)) : null,
      onDecrease: widget.enabled ? () => widget.onSeek(widget.position - const Duration(seconds: 10)) : null,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final bar = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: widget.enabled ? (d) => _set(d.localPosition.dx, w) : null,
          onHorizontalDragUpdate: widget.enabled ? (d) => _set(d.localPosition.dx, w) : null,
          onHorizontalDragEnd: widget.enabled ? (_) => _commit() : null,
          onTapUp: widget.enabled
              ? (d) {
                  _set(d.localPosition.dx, w);
                  _commit();
                }
              : null,
          child: widget.style == ProgressBarStyle.glass ? _glass(f, w, left, right) : _line(f, w),
        );
        if (widget.style == ProgressBarStyle.glass || !widget.showTimes) return bar;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            bar,
            const SizedBox(height: AuraSpace.xxs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(left, style: T.body(13, weight: FontWeight.w500).copyWith(fontFeatures: T.tabular)),
                Text(right, style: T.body(13, weight: FontWeight.w500).copyWith(fontFeatures: T.tabular)),
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _line(double f, double w) => SizedBox(
        height: 28,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(height: 5, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(AuraRadius.small))),
            Container(width: w * f, height: 5, decoration: BoxDecoration(color: widget.accent, borderRadius: BorderRadius.circular(AuraRadius.small))),
            if (_drag != null)
              Positioned(
                left: (w * f - 8).clamp(0, w - 16),
                child: Container(width: 16, height: 16, decoration: BoxDecoration(color: widget.accent, shape: BoxShape.circle)),
              ),
          ],
        ),
      );

  Widget _glass(double f, double w, String left, String right) => SizedBox(
        height: 40,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AuraRadius.full),
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AuraRadius.full),
                  border: Border.all(color: LulamaTokens.glassStroke),
                ),
              ),
              Container(width: w * f, color: Colors.white.withValues(alpha: 0.32)),
              Positioned(left: (w * f - 1.5).clamp(0, w - 3), top: 6, bottom: 6, child: Container(width: 3, color: widget.accent)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(left, style: T.body(14, weight: FontWeight.w600).copyWith(fontFeatures: T.tabular)),
                    Text(right, style: T.body(14, weight: FontWeight.w600).copyWith(fontFeatures: T.tabular)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
