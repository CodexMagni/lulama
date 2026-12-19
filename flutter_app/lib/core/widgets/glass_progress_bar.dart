import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../utils/duration_format.dart';

/// `capsule`: the thin Apple-Music-style bar (4.5 dp, no knob at rest,
/// thickening while you drag) with times underneath and an optional
/// centred label (the real file format).
enum ProgressBarStyle { line, glass, capsule }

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
    this.marks = const [],
    this.loopFrom,
    this.loopTo,
    this.center,
    this.color,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final Color accent;
  final ProgressBarStyle style;
  final bool showTimes;
  final bool remainingTime;
  final bool enabled;

  /// Song moments, shown as small dots on the bar.
  final List<Duration> marks;

  /// The A–B loop, shown as a band (A alone shows as a tick).
  final Duration? loopFrom;
  final Duration? loopTo;

  /// Shown between the two times ([ProgressBarStyle.capsule]).
  final Widget? center;

  /// Track / time colour for the capsule style (white over artwork).
  final Color? color;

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

  double _frac(Duration d) {
    final total = widget.duration.inMilliseconds;
    if (total <= 0) return 0;
    return (d.inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// Loop band and moment dots, laid over the bar ([h] tall).
  List<Widget> _overlays(double w, double h) {
    final warm = Aura.of(context).warm ?? widget.accent;
    final from = widget.loopFrom, to = widget.loopTo;
    return [
      if (from != null)
        Positioned(
          key: const ValueKey('seek-loop'),
          left: w * _frac(from),
          width: to == null ? 2 : math.max(2, w * (_frac(to) - _frac(from))),
          top: (h - 11) / 2,
          height: 11,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: warm.withValues(alpha: to == null ? 0.9 : 0.28),
                border: to == null ? null : Border.symmetric(vertical: BorderSide(color: warm, width: 2)),
              ),
            ),
          ),
        ),
      if (widget.duration > Duration.zero)
        for (final m in widget.marks)
          Positioned(
            key: ValueKey('seek-mark-${m.inMilliseconds}'),
            left: (w * _frac(m) - 4).clamp(0, math.max(0, w - 8)).toDouble(),
            top: (h - 8) / 2,
            child: IgnorePointer(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: warm,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black.withValues(alpha: 0.35)),
                ),
              ),
            ),
          ),
    ];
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
          child: switch (widget.style) {
            ProgressBarStyle.glass => _glass(f, w, left, right),
            ProgressBarStyle.capsule => _capsule(f, w),
            ProgressBarStyle.line => _line(f, w),
          },
        );
        if (widget.style == ProgressBarStyle.capsule && widget.showTimes) {
          final ink = widget.color ?? Aura.of(context).text;
          final times = T.body(12, weight: FontWeight.w500, color: ink.withValues(alpha: 0.65)).copyWith(fontFeatures: T.tabular);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              bar,
              Row(
                children: [
                  SizedBox(width: 56, child: Text(left, style: times)),
                  Expanded(child: Center(child: widget.center ?? const SizedBox())),
                  SizedBox(width: 56, child: Text(right, textAlign: TextAlign.right, style: times)),
                ],
              ),
            ],
          );
        }
        if (widget.style == ProgressBarStyle.glass || widget.style == ProgressBarStyle.capsule || !widget.showTimes) return bar;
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
            ..._overlays(w, 28),
            if (_drag != null)
              Positioned(
                left: (w * f - 8).clamp(0, w - 16),
                child: Container(width: 16, height: 16, decoration: BoxDecoration(color: widget.accent, shape: BoxShape.circle)),
              ),
          ],
        ),
      );

  Widget _capsule(double f, double w) {
    final ink = widget.color ?? Aura.of(context).text;
    final h = _drag == null ? 4.5 : 9.0;
    return SizedBox(
      height: 30,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AnimatedContainer(
            duration: AuraMotion.of(context, AuraMotion.fast),
            height: h,
            decoration: BoxDecoration(color: ink.withValues(alpha: 0.24), borderRadius: BorderRadius.circular(AuraRadius.full)),
          ),
          AnimatedContainer(
            duration: AuraMotion.of(context, AuraMotion.fast),
            width: w * f,
            height: h,
            decoration: BoxDecoration(color: ink.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(AuraRadius.full)),
          ),
          ..._overlays(w, 30),
        ],
      ),
    );
  }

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
              ..._overlays(w, 40),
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
