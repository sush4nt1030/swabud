import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';
import 'tools.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.data, app.account, app.data.clock]),
        builder: (context, _) {
          final f = app.data.feed;
          if (f == null) return const Center(child: CircularProgressIndicator());
          return _HomeBody(f);
        },
      );
}

class _HomeBody extends StatelessWidget {
  final Feed f;
  const _HomeBody(this.f);

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final now = app.data.clock.value;
    final withPh = [for (final o in f.listings) (o, phase(o, now))];
    final live = [for (final x in withPh) if (!x.$2.isClosed) x];
    final nOpen = withPh.where((x) => x.$2.isOpenish).length;
    final nUp = withPh.where((x) => x.$2.s == 'upcoming' || x.$2.s == 'recurring').length;
    final deadlines = [for (final x in live) if ((x.$2.s == 'closing' || x.$2.s == 'open') && x.$2.v == 'Closes') x]
      ..sort((a, b) => a.$2.t!.compareTo(b.$2.t!));
    final happening = [for (final x in live) if ((x.$2.s == 'live' || x.$2.s == 'upcoming') && x.$2.t != null) x]
      ..sort((a, b) => a.$2.t!.compareTo(b.$2.t!));
    final fresh = [for (final x in live) if (x.$1.verified.isNotEmpty) x.$1]
      ..sort((a, b) => b.verified.compareTo(a.verified) != 0 ? b.verified.compareTo(a.verified) : a.title.compareTo(b.title));
    int countPlace(String k) => live.where((x) => x.$1.place.contains(k)).length;
    final near = <(String, String, int)>[
      ('valley', 'Kathmandu valley', countPlace('valley')),
      ('outside', 'Outside the valley', countPlace('outside')),
      ('anywhere', 'Online or anywhere', countPlace('anywhere')),
      for (final p in f.provinces) (p.id, p.name, countPlace(p.id)),
    ].where((x) => x.$3 > 0).toList();
    int catCount(String c) => live.where((x) => x.$1.category == c).length;

    return RefreshIndicator(
      color: navy,
      backgroundColor: lime,
      onRefresh: app.data.refresh,
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 60,
            titleSpacing: 20,
            title: const SwLogo(height: 19),
            actions: [
              IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.search_rounded),
                onPressed: () => openExplore(focusSearch: true),
              ),
              const AccountAction(),
            ],
          ),
          SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const OfflineBanner(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.account.signedIn ? 'Namaste, ${app.account.firstName}' : 'Namaste',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: s.accent)),
                  const SizedBox(height: 6),
                  Text('Find your next opportunity', style: display(31, color: s.ink, height: 1.08)),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '$nOpen', style: TextStyle(fontWeight: FontWeight.w800, color: s.ink)),
                      const TextSpan(text: ' open now, '),
                      TextSpan(text: '$nUp', style: TextStyle(fontWeight: FontWeight.w800, color: s.ink)),
                      const TextSpan(text: ' coming up, all checked at the source'),
                    ]),
                    style: TextStyle(fontSize: 15, color: s.ink2, height: 1.45),
                  ),
                  const SizedBox(height: 18),
                  _SearchPill(onTap: () => openExplore(focusSearch: true)),
                ]),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: f.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 4),
                  itemBuilder: (context, i) {
                    final c = f.categories[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => openExplore(cat: c.id),
                      child: SizedBox(
                        width: 84,
                        child: Column(children: [
                          const SizedBox(height: 4),
                          CatBadge(c.id, size: 54),
                          const SizedBox(height: 7),
                          Text(c.short,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: s.ink)),
                          Text('${catCount(c.id)} open', style: TextStyle(fontSize: 11.5, color: s.muted)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              SectionHead('Next deadlines', action: 'See all', onAction: () => openExplore(status: 'open')),
              _Rail([for (final x in deadlines.take(10)) x.$1]),
              if (!app.account.signedIn) const _JoinCard(),
              if (happening.isNotEmpty) ...[
                SectionHead('Happening now and coming up', action: 'See all', onAction: () => openExplore(status: 'upcoming')),
                _Rail([for (final x in happening.take(10)) x.$1]),
              ],
              SectionHead('Near you', action: 'Map', onAction: () => openTool(context, 'map')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in near)
                    ActionChip(
                      avatar: Icon(n.$1 == 'anywhere' ? Icons.wifi_rounded : Icons.place_outlined, size: 17, color: s.ink2),
                      label: Text('${n.$2}  ${n.$3}'),
                      onPressed: () => openExplore(place: n.$1),
                    ),
                ]),
              ),
              const SectionHead('Recently verified'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [for (final o in fresh.take(6)) _FreshRow(o)]),
              ),
              const SectionHead('Student tools'),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ToolGrid()),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                child: Row(children: [
                  Icon(Icons.verified_outlined, size: 18, color: s.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Every listing is checked on the organizer\'s official website before it goes up.',
                        style: TextStyle(fontSize: 13, color: s.muted)),
                  ),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchPill({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Material(
      color: s.surface,
      shape: StadiumBorder(side: BorderSide(color: s.lineStrong)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(children: [
            Icon(Icons.search_rounded, color: s.muted),
            const SizedBox(width: 12),
            Text('Search internships, jobs, CTFs', style: TextStyle(fontSize: 15, color: s.muted)),
          ]),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  final List<Opp> items;
  const _Rail(this.items);
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('Nothing here right now.', style: Theme.of(context).textTheme.bodyMedium),
      );
    }
    return SizedBox(
      height: 212,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) => RailCard(items[i]),
      ),
    );
  }
}

class _JoinCard extends StatelessWidget {
  const _JoinCard();
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: lime.withValues(alpha: 0.35)),
        gradient: LinearGradient(colors: [
          Color.alphaBlend(lime.withValues(alpha: s.dark ? 0.10 : 0.16), s.surface),
          s.surface,
        ]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: lime, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.bookmark_added_outlined, color: navy),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('Save, track and get reminders', style: Theme.of(context).textTheme.titleMedium)),
        ]),
        const SizedBox(height: 10),
        Text('A free account unlocks official links and how to apply, and keeps your saved list on every device.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: () => openSignIn(context, signUp: true), child: const Text('Create a free account')),
        ),
      ]),
    );
  }
}

class _FreshRow extends StatelessWidget {
  final Opp o;
  const _FreshRow(this.o);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => openOpp(context, o),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(children: [
          CatBadge(o.category, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: s.ink)),
              const SizedBox(height: 2),
              Text('${o.organizer} · checked ${fmtIso(o.verified, year: false)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: s.muted)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: s.muted),
        ]),
      ),
    );
  }
}
