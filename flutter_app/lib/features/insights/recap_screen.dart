import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/logic/listening_insights.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import 'insights_controller.dart';
import 'stats_screen.dart' show hourLabel;

/// One recap card: a big line and a few quiet ones.
class RecapCard {
  const RecapCard(this.kicker, this.headline, [this.lines = const []]);
  final String kicker;
  final String headline;
  final List<String> lines;
}

/// The story cards for a recap, in order. Cards with nothing to say are
/// left out.
List<RecapCard> recapCards(Recap r) {
  final s = r.stats;
  return [
    RecapCard('Your ${r.year} in music', '${fmtCount(r.minutes)} minutes', [
      '${fmtCount(s.plays)} plays on ${s.activeDays} ${s.activeDays == 1 ? 'day' : 'days'}',
    ]),
    if (s.topSongs.isNotEmpty)
      RecapCard('Your song of the year', s.topSongs.first.$1.title, [
        s.topSongs.first.$1.artist,
        'Played ${s.topSongs.first.$2} times',
      ]),
    if (s.topArtists.isNotEmpty)
      RecapCard('Your top artists', s.topArtists.first.$1, [
        for (final (i, a) in s.topArtists.indexed.skip(1)) '${i + 1}. ${a.$1}',
      ]),
    if (r.topAlbum case (final title, final artist)?) RecapCard('Album you lived in', title, [artist]),
    if (s.busiestHour != null)
      RecapCard('When you listened', r.busiestMonth == null ? hourLabel(s.busiestHour!) : DateFormat.MMMM().format(DateTime(r.year, r.busiestMonth!)), [
        'Most around ${hourLabel(s.busiestHour!)}',
        if (s.longestStreak > 1) '${s.longestStreak} days in a row at best',
      ]),
    if (r.newArtists > 0)
      RecapCard('New to you', '${r.newArtists} ${r.newArtists == 1 ? 'artist' : 'artists'}', ['heard for the first time this year']),
  ];
}

class RecapScreen extends ConsumerStatefulWidget {
  const RecapScreen({super.key, required this.year});
  final int year;

  @override
  ConsumerState<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends ConsumerState<RecapScreen> {
  final _page = PageController();
  final _keys = <int, GlobalKey>{};
  var _index = 0;
  var _sharing = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  /// Draws the card on screen into a PNG and opens the phone's share sheet.
  /// The picture is made on the phone; LULAMA sends nothing itself.
  Future<void> _share(RecapCard card) async {
    final boundary = _keys[_index]?.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || _sharing) return;
    setState(() => _sharing = true);
    try {
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/lulama-recap-${widget.year}-${_index + 1}.png');
      await f.writeAsBytes(png!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: '${card.kicker}: ${card.headline}'));
    } catch (_) {
      if (mounted) showToast(context, 'Could not make the picture');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final recap = ref.watch(recapProvider(widget.year));
    return Scaffold(
      backgroundColor: a.background,
      body: SafeArea(
        child: switch (recap) {
          AsyncData(value: null) => Column(children: [
              ScreenHeader(title: '${widget.year} recap'),
              const Expanded(
                child: AuraEmptyState(
                  icon: LI.sparkles,
                  title: 'Not enough listening yet',
                  message: 'A recap needs at least $recapMinimumPlays plays in the year. Keep listening.',
                ),
              ),
            ]),
          AsyncData(:final value?) => _cards(context, recapCards(value)),
          AsyncError() => Column(children: [
              ScreenHeader(title: '${widget.year} recap'),
              const AuraErrorState(message: 'Could not read your play history.'),
            ]),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _cards(BuildContext context, List<RecapCard> cards) {
    final a = Aura.of(context);
    return Column(children: [
      ScreenHeader(
        title: '${widget.year} recap',
        trailing: AuraIconButton(icon: LI.share, label: 'Share this card as a picture', onTap: _sharing ? null : () => _share(cards[_index])),
      ),
      Expanded(
        child: PageView.builder(
          controller: _page,
          itemCount: cards.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.all(AuraSpace.lg),
            child: Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: RepaintBoundary(
                  key: _keys.putIfAbsent(i, GlobalKey.new),
                  child: RecapCardView(card: cards[i], year: widget.year, page: i + 1, of: cards.length),
                ),
              ),
            ),
          ),
        ),
      ),
      Semantics(
        label: 'Card ${_index + 1} of ${cards.length}',
        excludeSemantics: true,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < cards.length; i++)
            AnimatedContainer(
              duration: AuraMotion.of(context, AuraMotion.normal),
              curve: AuraMotion.standard,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _index ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == _index ? a.accent : a.text3, borderRadius: BorderRadius.circular(AuraRadius.full)),
            ),
        ]),
      ),
      const SizedBox(height: AuraSpace.lg),
    ]);
  }
}

/// The card as drawn (and as shared): artwork-coloured gradient, big type.
class RecapCardView extends StatelessWidget {
  const RecapCardView({super.key, required this.card, required this.year, required this.page, required this.of});
  final RecapCard card;
  final int year;
  final int page;
  final int of;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Container(
      padding: const EdgeInsets.all(AuraSpace.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AuraRadius.large),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a.tint, a.background]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('LULAMA · $year', style: AuraType.caption.copyWith(color: a.text2, letterSpacing: 1.4)),
        const Spacer(),
        Text(card.kicker.toUpperCase(), style: AuraType.caption.copyWith(color: a.accent, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
        const SizedBox(height: AuraSpace.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(card.headline, maxLines: 3, style: AuraType.display.copyWith(color: a.text, fontSize: 40, height: 1.05)),
          ),
        ),
        const SizedBox(height: AuraSpace.md),
        for (final l in card.lines) Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text2)),
        const Spacer(flex: 2),
        Text('$page / $of', style: AuraType.caption.copyWith(color: a.text3)),
      ]),
    );
  }
}
