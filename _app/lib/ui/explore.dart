import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

class Filters {
  String cat = '', place = 'all', status = 'all', region = 'all', level = 'all', sort = 'soon';
  bool free = false, paid = false;

  Filters copy() => Filters()
    ..cat = cat
    ..place = place
    ..status = status
    ..region = region
    ..level = level
    ..sort = sort
    ..free = free
    ..paid = paid;

  /// Filters in the sheet that are switched on (the category chips are counted separately).
  int get active =>
      (place != 'all' ? 1 : 0) +
      (status != 'all' ? 1 : 0) +
      (region != 'all' ? 1 : 0) +
      (level != 'all' ? 1 : 0) +
      (sort != 'soon' ? 1 : 0) +
      (free ? 1 : 0) +
      (paid ? 1 : 0);
}

const _catWords = {
  'hackathon': 'hackathons', 'hackathons': 'hackathons', 'competition': 'hackathons', 'competitions': 'hackathons',
  'ctf': 'ctf', 'ctfs': 'ctf',
  'internship': 'internships', 'internships': 'internships', 'fellowship': 'internships', 'fellowships': 'internships',
  'job': 'jobs', 'jobs': 'jobs', 'vacancy': 'jobs', 'vacancies': 'jobs', 'traineeship': 'jobs', 'trainee': 'jobs',
  'scholarship': 'scholarships', 'scholarships': 'scholarships',
  'event': 'events', 'events': 'events', 'conference': 'events', 'meetup': 'events', 'workshop': 'events',
  'course': 'courses', 'courses': 'courses', 'certification': 'courses', 'certificate': 'courses',
  'volunteer': 'volunteering', 'volunteering': 'volunteering',
  'program': 'programs', 'programs': 'programs', 'programme': 'programs', 'programmes': 'programs',
};
const _valleyWords = {'kathmandu', 'valley', 'lalitpur', 'bhaktapur', 'patan'};
final _stop = RegExp(
    r'^(show|find|me|i|want|need|for|the|a|an|and|or|with|of|to|in|on|at|any|some|all|student|students|opportunity|opportunities|please|near)$');

bool _term(Opp o, String w, Feed f) {
  if (o.searchText.contains(w)) return true;
  final c = _catWords[w];
  if (c != null) return o.category == c;
  if (w == 'online' || w == 'remote') return o.modeKey != 'inperson';
  if (w == 'free') return o.free;
  if (w == 'paid') return o.pay == 'Paid';
  if (_valleyWords.contains(w)) return o.place.contains('valley');
  for (final p in f.provinces) {
    if (p.name.toLowerCase() == w || p.id == w) return o.place.contains(p.id);
  }
  return false;
}

bool _statusOk(String s, String f) => switch (f) {
      'all' => s != 'closed',
      'open' => s == 'open' || s == 'closing' || s == 'rolling',
      'closing' => s == 'closing',
      'live' => s == 'live',
      'upcoming' => s == 'upcoming' || s == 'recurring',
      _ => true,
    };

List<Opp> applyFilters(Feed f, Filters x, String query, int now, {required bool member}) {
  final terms = query.toLowerCase().split(RegExp(r'[^a-z0-9+.#]+')).where((w) => w.isNotEmpty && !_stop.hasMatch(w)).toList();
  final out = <Opp>[];
  for (final o in f.listings) {
    final s = phase(o, now).s;
    if (x.cat.isNotEmpty && o.category != x.cat) continue;
    if (x.place != 'all' && !o.place.contains(x.place)) continue;
    if (x.paid && o.pay != 'Paid') continue;
    if (!_statusOk(s, member ? x.status : 'all')) continue;
    if (member) {
      if (x.region != 'all' && o.region != x.region) continue;
      if (x.level != 'all' && o.level != x.level) continue;
      if (x.free && !o.free) continue;
    }
    if (!terms.every((w) => _term(o, w, f))) continue;
    out.add(o);
  }
  final sort = member ? x.sort : 'soon';
  if (sort == 'new') {
    out.sort((a, b) => b.verified.compareTo(a.verified));
  } else if (sort == 'az') {
    out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  } else {
    out.sort((a, b) => compareOpps(a, b, now));
  }
  return out;
}

String placeName(Feed f, String k) => switch (k) {
      'all' => 'Anywhere in Nepal or online',
      'anywhere' => 'Online or across Nepal',
      'outside' => 'Outside the Kathmandu valley',
      'valley' => 'Kathmandu valley',
      _ => '${f.provinces.firstWhere((p) => p.id == k, orElse: () => Province(k, k)).name} Province',
    };

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> with TickerProviderStateMixin {
  final _q = TextEditingController();
  final _focus = FocusNode();
  var _f = Filters();
  TabController? _tabs;
  List<String> _catIds = const [];

  @override
  void initState() {
    super.initState();
    exploreRequest.addListener(_onRequest);
    _q.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRequest());
  }

  @override
  void dispose() {
    exploreRequest.removeListener(_onRequest);
    _q.dispose();
    _focus.dispose();
    _tabs?.dispose();
    super.dispose();
  }

  void _ensureTabs(Feed f) {
    final ids = ['', for (final c in f.categories) c.id];
    if (_tabs != null && ids.join(',') == _catIds.join(',')) return;
    final old = _tabs;
    _catIds = ids;
    _tabs = TabController(length: ids.length, vsync: this)
      ..addListener(() {
        if (!_tabs!.indexIsChanging) tapFeedback();
      });
    old?.dispose();
  }

  void _onRequest() {
    final r = exploreRequest.value;
    if (r == null) return;
    exploreRequest.value = null;
    setState(() {
      _f = Filters()
        ..place = r.place ?? 'all'
        ..status = r.status ?? 'all';
      _q.text = r.query ?? '';
    });
    final i = _catIds.indexOf(r.cat ?? '');
    if (_tabs != null && i >= 0) _tabs!.animateTo(i);
    if (r.focusSearch) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  void _clear() => setState(() {
        _f = Filters();
        _q.clear();
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.data, app.account, app.data.clock]),
        builder: (context, _) {
          final f = app.data.feed;
          if (f == null) return const Center(child: CircularProgressIndicator());
          _ensureTabs(f);
          final s = context.sw;
          final member = app.account.signedIn;
          final now = app.data.clock.value;
          final lists = [
            for (final id in _catIds) applyFilters(f, _f.copy()..cat = id, _q.text, now, member: member),
          ];
          final filtered = _f.active > 0 || _q.text.isNotEmpty;
          return SafeArea(
            bottom: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: Text('Explore', style: display(32, color: s.ink))),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${lists.first.length} listings', style: txt(14, FontWeight.w700, s.muted, 1.2)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _q,
                      focusNode: _focus,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _focus.unfocus(),
                      style: txt(16, FontWeight.w600, s.ink, 1.2),
                      decoration: InputDecoration(
                        hintText: 'Search: free online CTF, paid internship…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _q.text.isEmpty
                            ? null
                            : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close_rounded), onPressed: _q.clear),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: s.accent, width: 1.8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Badge(
                    isLabelVisible: _f.active > 0,
                    label: Text('${_f.active}'),
                    backgroundColor: s.crimson,
                    textColor: Colors.white,
                    child: IconButton.filled(
                      tooltip: 'Filters',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(54, 54),
                        backgroundColor: s.dark ? lime : navy,
                        foregroundColor: s.dark ? navy : Colors.white,
                      ),
                      icon: const Icon(Icons.tune_rounded),
                      onPressed: () => _openSheet(f),
                    ),
                  ),
                ]),
              ),
              TabBar(
                controller: _tabs,
                isScrollable: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tabs: [
                  for (var i = 0; i < _catIds.length; i++)
                    Tab(
                      height: 40,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(i == 0 ? 'All' : f.cat(_catIds[i]).short),
                        const SizedBox(width: 6),
                        Opacity(opacity: 0.6, child: Text('${lists[i].length}')),
                      ]),
                    ),
                ],
              ),
              if (filtered)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
                  child: Row(children: [
                    Icon(Icons.filter_alt_rounded, size: 17, color: s.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [if (_q.text.isNotEmpty) '"${_q.text}"', if (_f.active > 0) '${_f.active} filter${_f.active == 1 ? '' : 's'} on']
                            .join(' and '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: txt(13.5, FontWeight.w600, s.ink2, 1.2),
                      ),
                    ),
                    TextButton(onPressed: _clear, child: const Text('Clear')),
                  ]),
                ),
              const SizedBox(height: 4),
              const OfflineBanner(),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    for (final res in lists)
                      RefreshIndicator(
                        color: navy,
                        backgroundColor: lime,
                        onRefresh: app.data.refresh,
                        child: res.isEmpty
                            ? ListView(children: [
                                EmptyState(
                                  icon: Icons.search_off_rounded,
                                  title: 'Nothing matches',
                                  text: 'Try fewer words, another category, or clear the filters.',
                                  button: filtered ? 'Clear filters' : null,
                                  onButton: _clear,
                                ),
                              ])
                            : ListView.separated(
                                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: const EdgeInsets.only(top: 4, bottom: 24),
                                itemCount: res.length,
                                separatorBuilder: (_, _) => const Divider(indent: 80, endIndent: 20),
                                itemBuilder: (context, i) => OppRow(res[i]),
                              ),
                      ),
                  ],
                ),
              ),
            ]),
          );
        },
      );

  Future<void> _openSheet(Feed f) async {
    final draft = _f.copy();
    final member = app.account.signedIn;
    final res = await showModalBottomSheet<Filters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(builder: (context, set) {
        final s = context.sw;
        final n = applyFilters(f, draft, _q.text, app.data.clock.value, member: member).length;
        Widget label(String t) => Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 8),
              child: Text(t, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: s.ink2)),
            );
        Widget choices(List<(String, String)> opts, String value, void Function(String) pick, {bool enabled = true}) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in opts)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(o.$2),
                    selected: value == o.$1,
                    side: BorderSide(color: value == o.$1 ? s.accent : s.lineStrong),
                    onSelected: enabled ? (_) => set(() => pick(o.$1)) : null,
                  ),
              ],
            );
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.95,
          minChildSize: 0.4,
          builder: (context, sc) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
              child: Row(children: [
                Expanded(child: Text('Filters', style: Theme.of(context).textTheme.headlineSmall)),
                IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ]),
            ),
            Expanded(
              child: ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                label('Join from'),
                choices([
                  ('all', 'Anywhere'),
                  ('anywhere', 'Online or across Nepal'),
                  ('valley', 'Kathmandu valley'),
                  ('outside', 'Outside the valley'),
                  for (final p in f.provinces) (p.id, p.name),
                ], draft.place, (v) => draft.place = v),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Paid internships only'),
                  value: draft.paid,
                  onChanged: (v) => set(() => draft.paid = v),
                ),
                if (!member)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: s.surface2, borderRadius: BorderRadius.circular(16), border: Border.all(color: s.line)),
                    child: Row(children: [
                      Icon(Icons.lock_outline_rounded, size: 20, color: s.muted),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Sign in for status, where, level, cost and sort filters.',
                              style: TextStyle(fontSize: 13.5, color: s.ink2))),
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await openSignIn(this.context);
                        },
                        child: const Text('Sign in'),
                      ),
                    ]),
                  ),
                Opacity(
                  opacity: member ? 1 : 0.45,
                  child: IgnorePointer(
                    ignoring: !member,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      label('Status'),
                      choices([
                        ('all', 'Open or coming up'),
                        ('open', 'Open now'),
                        ('closing', 'Closing soon'),
                        ('live', 'Happening now'),
                        ('upcoming', 'Coming up'),
                      ], draft.status, (v) => draft.status = v),
                      label('Where'),
                      choices([('all', 'Anywhere'), ('nepal', 'In Nepal'), ('online', 'Online'), ('abroad', 'Abroad')],
                          draft.region, (v) => draft.region = v),
                      label('Level'),
                      choices([('all', 'Any level'), for (final l in f.levels) (l, l)], draft.level, (v) => draft.level = v),
                      label('Sort'),
                      choices([('soon', 'Closing soonest'), ('new', 'Recently checked'), ('az', 'A to Z')], draft.sort,
                          (v) => draft.sort = v),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Free only'),
                        value: draft.free,
                        onChanged: (v) => set(() => draft.free = v),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: s.line))),
              child: Row(children: [
                OutlinedButton(
                  onPressed: () => set(() {
                    final c = draft.cat;
                    draft
                      ..place = 'all'
                      ..status = 'all'
                      ..region = 'all'
                      ..level = 'all'
                      ..sort = 'soon'
                      ..free = false
                      ..paid = false
                      ..cat = c;
                  }),
                  child: const Text('Clear all'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, draft),
                    child: Text('Show $n result${n == 1 ? '' : 's'}'),
                  ),
                ),
              ]),
            ),
          ]),
        );
      }),
    );
    if (res != null) setState(() => _f = res);
  }
}
