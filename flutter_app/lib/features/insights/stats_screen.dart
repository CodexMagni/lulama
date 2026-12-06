import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/listening_insights.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import 'insights_controller.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String hourLabel(int h) => h == 0 ? '12 am' : h < 12 ? '$h am' : h == 12 ? '12 pm' : '${h - 12} pm';

/// Listening stats: counted on the phone from your own play history.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final period = ref.watch(statsPeriodProvider);
    final stats = ref.watch(statsProvider);
    final year = recapYear(ref.read(insightsNowProvider)());
    final recap = ref.watch(recapProvider(year)).value;
    return Scaffold(
      backgroundColor: a.background,
      body: SafeArea(
        child: CustomScrollView(slivers: [
          const SliverToBoxAdapter(child: ScreenHeader(title: 'Your listening')),
          SliverToBoxAdapter(
            child: SizedBox(
              height: AuraIcon.target,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
                children: [
                  for (final p in StatsPeriod.values) ...[
                    AuraChip(label: p.label, selected: p == period, onTap: () => ref.read(statsPeriodProvider.notifier).set(p)),
                    const SizedBox(width: AuraSpace.xs),
                  ],
                ],
              ),
            ),
          ),
          if (recap != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.md, AuraSpace.page, 0),
                child: AuraButton.primary(label: 'Your $year recap', icon: LI.sparkles, expand: true, onTap: () => context.push('/recap/$year')),
              ),
            ),
          ...switch (stats) {
            AsyncData(:final value) when value.isEmpty => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: AuraEmptyState(
                    icon: LI.chart,
                    title: 'Nothing to count yet',
                    message: 'Play some music and your stats appear here. They are counted on this phone and never leave it.',
                  ),
                ),
              ],
            AsyncData(:final value) => _body(context, ref, value),
            AsyncError() => [
                const SliverToBoxAdapter(child: AuraErrorState(message: 'Could not read your play history.')),
              ],
            _ => [const SliverToBoxAdapter(child: AuraSkeleton(rows: 4))],
          },
          const SliverToBoxAdapter(child: SizedBox(height: AuraSpace.xxl)),
        ]),
      ),
    );
  }

  List<Widget> _body(BuildContext context, WidgetRef ref, ListeningStats s) {
    final a = Aura.of(context);
    final h = s.listened.inHours;
    final time = h >= 1 ? '$h h ${s.listened.inMinutes % 60} min' : '${s.listened.inMinutes} min';
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.lg, AuraSpace.page, 0),
          child: Column(children: [
            Row(children: [
              Expanded(child: StatTile(value: time, label: 'listened')),
              const SizedBox(width: AuraSpace.sm),
              Expanded(child: StatTile(value: fmtCount(s.plays), label: s.plays == 1 ? 'play' : 'plays')),
            ]),
            const SizedBox(height: AuraSpace.sm),
            Row(children: [
              Expanded(child: StatTile(value: '${(s.skipRate * 100).round()}%', label: 'skipped')),
              const SizedBox(width: AuraSpace.sm),
              Expanded(child: StatTile(value: '${s.longestStreak}', label: s.longestStreak == 1 ? 'day streak' : 'days in a row')),
            ]),
          ]),
        ),
      ),
      SliverToBoxAdapter(
        child: AuraSectionHeader('When you listen',
            subtitle: s.busiestHour == null ? null : 'Most around ${hourLabel(s.busiestHour!)}, on ${_weekdays[s.busiestWeekday!]}s'),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          child: MinuteBars(
            title: 'Minutes by hour of day',
            values: s.byHour,
            labelOf: hourLabel,
            axis: const {0: '12 am', 6: '6 am', 12: '12 pm', 18: '6 pm'},
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AuraSpace.lg)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          child: MinuteBars(
            title: 'Minutes by day of the week',
            values: s.byWeekday,
            labelOf: (i) => _weekdays[i],
            axis: {for (var i = 0; i < 7; i++) i: _weekdays[i]},
          ),
        ),
      ),
      if (s.topSongs.isNotEmpty) ...[
        const SliverToBoxAdapter(child: AuraSectionHeader('Top songs')),
        SliverList.builder(
          itemCount: s.topSongs.length,
          itemBuilder: (_, i) {
            final (t, n) = s.topSongs[i];
            return AuraSongRow(
              track: t,
              subtitle: '${t.artist} · $n ${n == 1 ? 'play' : 'plays'}',
              leading: SizedBox(width: 20, child: Text('${i + 1}', style: AuraType.caption.copyWith(color: a.text2, fontFeatures: AuraType.tabular))),
              onTap: () => ref.read(playerProvider).playList([for (final e in s.topSongs) e.$1], index: i, from: 'your top songs'),
            );
          },
        ),
      ],
      if (s.topArtists.isNotEmpty) ...[
        const SliverToBoxAdapter(child: AuraSectionHeader('Top artists')),
        SliverList.builder(
          itemCount: s.topArtists.length,
          itemBuilder: (_, i) {
            final (name, d) = s.topArtists[i];
            return Semantics(
              button: true,
              label: '$name, ${d.inMinutes} minutes',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => context.push('/artist/${Uri.encodeComponent(name)}'),
                child: SizedBox(
                  height: AuraIcon.target + AuraSpace.xs,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
                    child: Row(children: [
                      SizedBox(width: 20 + AuraSpace.sm, child: Text('${i + 1}', style: AuraType.caption.copyWith(color: a.text2))),
                      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text))),
                      Text('${fmtCount(d.inMinutes)} min', style: AuraType.caption.copyWith(color: a.text2, fontFeatures: AuraType.tabular)),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ],
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.lg, AuraSpace.page, 0),
          child: Text(
            'Counted on this phone from what you play. A play under 30 seconds counts as a skip. Nothing is sent anywhere.',
            style: AuraType.caption.copyWith(color: a.text2),
          ),
        ),
      ),
    ];
  }
}

/// A headline number with a quiet label under it.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AuraSpace.md),
        decoration: BoxDecoration(color: a.card, borderRadius: BorderRadius.circular(AuraRadius.medium)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.title.copyWith(color: a.text, fontFeatures: AuraType.tabular)),
          Text(label, style: AuraType.caption.copyWith(color: a.text2)),
        ]),
      ),
    );
  }
}

/// Single-series bar chart of minutes: thin bars with rounded tops on a
/// baseline, a quiet axis, the peak labelled, and tap a bar for its value.
/// Screen readers get the whole series as text.
class MinuteBars extends StatefulWidget {
  const MinuteBars({super.key, required this.title, required this.values, required this.labelOf, required this.axis});
  final String title;
  final List<int> values;
  final String Function(int) labelOf;

  /// Index -> axis label (only some bars are labelled).
  final Map<int, String> axis;

  @override
  State<MinuteBars> createState() => _MinuteBarsState();
}

class _MinuteBarsState extends State<MinuteBars> {
  int? _picked;

  static const _height = 96.0;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final v = widget.values;
    final max = v.fold<int>(0, (m, x) => x > m ? x : m);
    final peak = max == 0 ? null : v.indexOf(max);
    final shown = _picked ?? peak;
    final summary = [for (var i = 0; i < v.length; i++) if (v[i] > 0) '${widget.labelOf(i)} ${v[i]} min'].join(', ');
    return Semantics(
      label: '${widget.title}. ${summary.isEmpty ? 'No listening yet' : summary}',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(widget.title, style: AuraType.caption.copyWith(color: a.text2))),
          if (shown != null)
            Text('${widget.labelOf(shown)} · ${v[shown]} min', style: AuraType.caption.copyWith(color: a.text, fontFeatures: AuraType.tabular)),
        ]),
        const SizedBox(height: AuraSpace.xs),
        LayoutBuilder(builder: (context, k) {
          final slot = k.maxWidth / v.length;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => setState(() => _picked = (d.localPosition.dx / slot).floor().clamp(0, v.length - 1)),
            child: SizedBox(
              height: _height,
              width: k.maxWidth,
              child: CustomPaint(painter: _BarsPainter(v, max, shown, a.accent, a.hairline)),
            ),
          );
        }),
        const SizedBox(height: AuraSpace.xxs),
        LayoutBuilder(builder: (context, k) {
          final slot = k.maxWidth / v.length;
          return SizedBox(
            height: 16,
            child: Stack(clipBehavior: Clip.none, children: [
              for (final MapEntry(:key, :value) in widget.axis.entries)
                Positioned(
                  left: key * slot,
                  width: v.length <= 7 ? slot : null,
                  child: Text(value, textAlign: v.length <= 7 ? TextAlign.center : TextAlign.start, style: AuraType.caption.copyWith(color: a.text2, fontSize: 11)),
                ),
            ]),
          );
        }),
      ]),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.max, this.picked, this.color, this.baseline);
  final List<int> values;
  final int max;
  final int? picked;
  final Color color;
  final Color baseline;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    const gap = 2.0;
    final w = (slot - gap).clamp(1.0, 18.0);
    canvas.drawLine(Offset(0, size.height - 0.5), Offset(size.width, size.height - 0.5), Paint()..color = baseline);
    if (max == 0) return;
    for (var i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;
      final h = (values[i] / max * (size.height - 4)).clamp(2.0, size.height);
      final x = i * slot + (slot - w) / 2;
      final r = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, size.height - h, w, h),
        topLeft: Radius.circular(w < 8 ? w / 2 : 4),
        topRight: Radius.circular(w < 8 ? w / 2 : 4),
      );
      canvas.drawRRect(r, Paint()..color = picked == null || picked == i ? color : color.withValues(alpha: 0.45));
    }
  }

  @override
  bool shouldRepaint(_BarsPainter o) => o.values != values || o.picked != picked || o.color != color;
}
