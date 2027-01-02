import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/nepali_date.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'
];

DateTime _nptNow(int now) => DateTime.fromMillisecondsSinceEpoch(now + kNptOffset, isUtc: true);

/// Passes for the deck: what closes next, then what starts next.
List<Opp> deckItems(Feed f, int now) {
  final closes = <(Opp, int)>[], starts = <(Opp, int)>[];
  for (final o in f.listings) {
    final ph = phase(o, now);
    if (ph.t == null || ph.isClosed) continue;
    if (ph.v == 'Closes') closes.add((o, ph.t!));
    if (ph.v == 'Starts' || ph.v == 'Opens') starts.add((o, ph.t!));
  }
  closes.sort((a, b) => a.$2.compareTo(b.$2));
  starts.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final x in closes.take(8)) x.$1, for (final x in starts.take(8 - closes.take(8).length)) x.$1];
}

bool _placeOk(Opp o, String place) =>
    place.isEmpty || place == 'anywhere' || o.place.contains(place) || o.place.contains('anywhere') || o.place.contains('across');

List<Opp> forYou(Feed f, int now) {
  final mine = {...app.settings.interests, ...app.account.interests.map((x) => x.toLowerCase())};
  final list = f.listings.where((o) {
    if (phase(o, now).isClosed) return false;
    if (mine.isNotEmpty && !mine.contains(o.category) && !mine.contains(f.cat(o.category).label.toLowerCase())) return false;
    return _placeOk(o, app.settings.place);
  }).toList()
    ..sort((a, b) => compareOpps(a, b, now));
  return list;
}

List<Opp> newest(Feed f, int now) =>
    f.listings.where((o) => !phase(o, now).isClosed).toList()..sort((a, b) => b.verified.compareTo(a.verified));

List<Opp> happening(Feed f, int now) {
  final out = <(Opp, int)>[];
  for (final o in f.listings) {
    final ph = phase(o, now);
    if (ph.s == 'live') out.add((o, 0));
    if (ph.v == 'Starts' && ph.t != null && ph.t! - now < 30 * kDay) out.add((o, ph.t!));
  }
  out.sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final x in out) x.$1];
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pc = PageController(viewportFraction: 0.86);
  int _tab = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.data, app.account, app.settings, app.data.clock]),
        builder: (context, _) {
          final f = app.data.feed;
          if (f == null) return const Center(child: CircularProgressIndicator());
          final s = context.sw;
          final now = app.data.clock.value;
          final deck = deckItems(f, now);
          final lists = [forYou(f, now), newest(f, now), happening(f, now)];
          final items = lists[_tab];
          final closingWeek = f.listings.where((o) => phase(o, now).s == 'closing').length;
          final openNow = f.listings.where((o) => phase(o, now).isOpenish).length;
          final counts = <String, int>{};
          for (final o in f.listings) {
            if (!phase(o, now).isClosed) counts[o.category] = (counts[o.category] ?? 0) + 1;
          }
          return SafeArea(
            bottom: false,
            child: RefreshIndicator(
            color: navy,
            backgroundColor: lime,
            onRefresh: app.data.refresh,
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(child: _Header(now, closingWeek, openNow)),
              const SliverToBoxAdapter(child: OfflineBanner()),
              if (deck.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 252,
                    child: PageView.builder(
                      controller: _pc,
                      itemCount: deck.length,
                      itemBuilder: (context, i) => AnimatedBuilder(
                        animation: _pc,
                        builder: (context, child) {
                          final page = _pc.hasClients && _pc.position.haveDimensions ? (_pc.page ?? 0) : 0.0;
                          final d = (page - i).abs().clamp(0.0, 1.0);
                          return Transform.scale(scale: 1 - d * 0.07, child: Opacity(opacity: 1 - d * 0.35, child: child));
                        },
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: PassCard(deck[i])),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _Dots(_pc, deck.length)),
              ],
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 104,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    children: [
                      for (final c in f.categories)
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => openExplore(cat: c.id),
                          child: SizedBox(
                            width: 78,
                            child: Column(children: [
                              CatTile(c.id, size: 52),
                              const SizedBox(height: 7),
                              Text(c.short,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: txt(12.5, FontWeight.w700, s.ink, 1.2)),
                              Text('${counts[c.id] ?? 0}', style: txt(11.5, FontWeight.w600, s.muted, 1.3)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedTabs(
                  Segmented(
                    labels: const ['For you', 'New', 'Happening'],
                    value: _tab,
                    onChanged: (v) => setState(() => _tab = v),
                  ),
                ),
              ),
              if (_tab == 0 && app.settings.interests.isEmpty && app.account.interests.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: Text('Tip: pick your interests in Me > Interests to tailor this list.',
                        style: txt(13.5, FontWeight.w500, s.muted, 1.4)),
                  ),
                ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: _tab == 2 ? Icons.event_busy_rounded : Icons.travel_explore_rounded,
                    title: _tab == 2 ? 'Nothing happening this month' : 'Nothing here yet',
                    text: _tab == 0
                        ? 'Nothing open matches your interests right now. Explore everything instead.'
                        : 'Check back soon: we add and recheck listings every week.',
                    button: 'Explore',
                    onButton: () => openExplore(),
                  ),
                )
              else
                SliverList.separated(
                  itemCount: items.length > 12 ? 12 : items.length,
                  separatorBuilder: (_, _) => const Divider(indent: 80, endIndent: 20),
                  itemBuilder: (context, i) => OppRow(items[i]),
                ),
              if (items.length > 12)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: OutlinedButton(
                      onPressed: () => openExplore(),
                      child: Text('See all ${items.length}'),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ]),
          ),
          );
        },
      );
}

class _Header extends StatelessWidget {
  final int now, closingWeek, openNow;
  const _Header(this.now, this.closingWeek, this.openNow);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final d = _nptNow(now);
    final bs = toBsParts(d.year, d.month, d.day);
    final hello = d.hour < 12 ? 'Good morning' : (d.hour < 17 ? 'Good afternoon' : 'Good evening');
    final acc = app.account;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${_weekdays[d.weekday - 1]}, ${d.day} ${_monthsLong[d.month - 1]}'),
                if (bs != null) TextSpan(text: '   ${bsMonthsNe[bs.m]} ${nd(bs.d)}', style: TextStyle(color: s.accent)),
              ]),
              style: txt(14, FontWeight.w700, s.muted, 1.2),
            ),
          ),
          IconButton(
            tooltip: 'Search',
            icon: Icon(Icons.search_rounded, color: s.ink),
            onPressed: () => openExplore(focusSearch: true),
          ),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => goTab(4),
            child: const Padding(padding: EdgeInsets.all(4), child: Avatar(size: 36)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(acc.signedIn ? '$hello,\n${acc.firstName}' : hello, style: display(32, color: s.ink, height: 1.08)),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 6, children: [
          _Stat(s.crimson, '$closingWeek closing this week'),
          _Stat(s.ok, '$openNow open now'),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final Color c;
  final String t;
  const _Stat(this.c, this.t);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Text(t, style: txt(14, FontWeight.w700, context.sw.ink2, 1.2)),
      ]);
}

class _Dots extends StatelessWidget {
  final PageController pc;
  final int n;
  const _Dots(this.pc, this.n);
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: pc,
        builder: (context, _) {
          final s = context.sw;
          final p = pc.hasClients && pc.position.haveDimensions ? (pc.page ?? 0).round() : 0;
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < n; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == p ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == p ? s.ink : s.lineStrong,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ]),
          );
        },
      );
}

class _PinnedTabs extends SliverPersistentHeaderDelegate {
  final Widget child;
  _PinnedTabs(this.child);
  @override
  double get minExtent => 68;
  @override
  double get maxExtent => 68;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => FrostBar(
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: child),
      );
  @override
  bool shouldRebuild(_PinnedTabs old) => true;
}
