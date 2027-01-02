import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/nepali_date.dart';
import '../data/saved.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

class DetailScreen extends StatelessWidget {
  final String slug;
  const DetailScreen({super.key, required this.slug});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.data, app.account, app.saved]),
        builder: (context, _) {
          final o = app.data.feed?.bySlug[slug];
          if (o == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.link_off_rounded,
                title: 'This listing was removed',
                text: 'It may have closed or been taken down after a check. Explore other opportunities instead.',
              ),
            );
          }
          return _Detail(o);
        },
      );
}

class _Detail extends StatelessWidget {
  final Opp o;
  const _Detail(this.o);

  String get _applyUrl => o.hasOfficialLink ? o.link : 'https://www.swabud.tech/${o.link}';

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed!;
    final member = app.account.signedIn;
    final c = s.cat(o.category);
    final related = [
      ...f.listings.where((x) => x.category == o.category && x.slug != o.slug && !phase(x).isClosed),
      ...f.listings.where((x) => x.category != o.category && !phase(x).isClosed),
    ].take(6).toList();
    final item = app.saved[o.slug];
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: Color.alphaBlend(c.withValues(alpha: s.dark ? 0.08 : 0.06), s.bg),
          title: Text(f.cat(o.category).short, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c)),
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => SharePlus.instance.share(ShareParams(
                text: '${o.title} (${o.organizer})\n${whenLine(o)}\n${o.webUrl}',
                subject: o.title,
              )),
            ),
            SaveButton(o, size: 24),
            const SizedBox(width: 6),
          ],
        ),
        SliverToBoxAdapter(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.alphaBlend(c.withValues(alpha: s.dark ? 0.08 : 0.06), s.bg), s.bg],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CatBadge(o.category, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(o.organizer, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: s.ink2)),
                ),
              ]),
              const SizedBox(height: 14),
              Text(o.title, style: display(26, color: s.ink, height: 1.15)),
              const SizedBox(height: 14),
              _Countdown(o),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          sliver: SliverList.list(children: [
            Text(o.summary, style: TextStyle(fontSize: 16.5, height: 1.55, color: s.ink)),
            const SizedBox(height: 18),
            _Facts(o, member: member),
            if (item != null) ...[const SizedBox(height: 18), _TrackerCard(o, item)],
            _H('Who can apply'),
            _P(o.who),
            _H('Dates'),
            _P(o.dates),
            if (member) ...[
              _H('How to apply'),
              for (final (i, st) in o.steps.indexed) _Step(i + 1, st),
              if (o.notes.isNotEmpty) _Note(o.notes),
              _H('What it costs and what you get'),
              _P('Cost: ${o.cost}'),
              const SizedBox(height: 6),
              _P('Benefits: ${o.benefits}'),
            ] else
              _LockCard(o),
            _CalendarRow(o, member: member),
            _H('Before you apply'),
            for (final t in const [
              'Open the official page and confirm the dates in Nepal time.',
              'Read the eligibility rules in full, including age and country.',
              'Never pay an agent or a third party to apply. Official programmes say clearly if there is a fee.',
              'Save a copy of your application and any confirmation email.',
            ])
              _Check(t),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => _report(context),
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Report a problem with this listing'),
            ),
            const SizedBox(height: 10),
            Text(
              o.verified.isNotEmpty ? 'Last verified by SWABUD on ${fmtIso(o.verified)}' : 'General listing, not individually dated',
              style: TextStyle(fontSize: 13, color: s.muted),
            ),
          ]),
        ),
        if (related.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionHead('You might also like')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.builder(itemCount: related.length, itemBuilder: (context, i) => OppCard(related[i], compact: true)),
          ),
        ],
      ]),
      bottomNavigationBar: _ApplyBar(o, url: _applyUrl),
    );
  }

  void _report(BuildContext context) {
    const issues = ['Wrong date or deadline', 'Link not working', 'Closed or cancelled', 'Eligibility is wrong', 'Looks like a scam', 'Something else'];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('What\'s wrong?', style: Theme.of(ctx).textTheme.headlineSmall),
          ),
          for (final t in issues)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(t),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                openEmail(context,
                    subject: 'Listing report: ${o.title}',
                    body: 'Problem: $t\nListing: ${o.title}\n${o.webUrl}\n\nDetails (what is wrong, and where did you see the correct information?):\n');
              },
            ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  final Opp o;
  const _Countdown(this.o);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: app.data.clock,
        builder: (context, now, _) {
          final s = context.sw;
          final ph = phase(o, now);
          final col = s.status(ph.s);
          final t = ph.t;
          Widget box(int n, String l) => Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: s.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: s.line),
                  ),
                  child: Column(children: [
                    Text('$n', style: display(24, color: s.ink).copyWith(fontFeatures: tabular)),
                    const SizedBox(height: 2),
                    Text(l, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: s.muted)),
                  ]),
                ),
              );
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: col.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: col.withValues(alpha: 0.28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                StatusPill(ph),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t == null ? (ph.done.isNotEmpty ? ph.done : whenLine(o)) : '${ph.v} ${fmtT(t)}, ${timeT(t)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: s.ink2),
                  ),
                ),
              ]),
              if (t != null && t > now) ...[
                const SizedBox(height: 12),
                Builder(builder: (context) {
                  final left = t - now;
                  return Row(children: [
                    box(left ~/ kDay, 'days'),
                    const SizedBox(width: 8),
                    box(left % kDay ~/ 3600000, 'hours'),
                    const SizedBox(width: 8),
                    box(left % 3600000 ~/ 60000, 'minutes'),
                  ]);
                }),
              ],
            ]),
          );
        },
      );
}

class _Facts extends StatelessWidget {
  final Opp o;
  final bool member;
  const _Facts(this.o, {required this.member});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final bsDeadline = o.deadline.isNotEmpty && (eod(o.deadline) ?? 0) > nowMs() ? bsText(o.deadline) : '';
    final bsEvent = o.start.isNotEmpty ? bsRange(o.start, o.end.isNotEmpty ? o.end : o.start) : '';
    final rows = <(IconData, String, String)>[
      (Icons.event_outlined, 'When', whenLine(o).isNotEmpty ? whenLine(o) : o.dates),
      if (bsDeadline.isNotEmpty) (Icons.calendar_today_outlined, 'Deadline in B.S.', bsDeadline),
      if (bsEvent.isNotEmpty) (Icons.calendar_month_outlined, 'Dates in B.S.', bsEvent),
      (Icons.place_outlined, 'Format and location', [o.mode, o.location].where((x) => x.isNotEmpty).join(' · ')),
      if (o.pay.isNotEmpty) (Icons.payments_outlined, 'Pay', o.pay == 'Paid' ? 'Paid (see benefits)' : 'Unpaid'),
      if (member && o.cost.isNotEmpty) (Icons.sell_outlined, 'Cost', o.cost),
      if (member && o.level.isNotEmpty) (Icons.school_outlined, 'Level', o.level),
    ];
    return Container(
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.line)),
      child: Column(children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: s.line, indent: 52),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(r.$1, size: 20, color: s.accent),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.$2, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: s.muted)),
                  const SizedBox(height: 2),
                  Text(r.$3, style: TextStyle(fontSize: 15, color: s.ink, height: 1.4)),
                ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _TrackerCard extends StatelessWidget {
  final Opp o;
  final SavedItem item;
  const _TrackerCard(this.o, this.item);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.accent.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.bookmark_rounded, size: 20, color: s.accent),
          const SizedBox(width: 8),
          Expanded(child: Text('In your tracker', style: Theme.of(context).textTheme.titleMedium)),
          TextButton(onPressed: () => editNote(context, o), child: Text(item.note.isEmpty ? 'Add note' : 'Edit note')),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final st in trackerStages)
            ChoiceChip(
              showCheckmark: false,
              label: Text(stageLabels[st]!),
              selected: item.status == st,
              side: BorderSide(color: item.status == st ? s.accent : s.lineStrong),
              onSelected: (_) => app.saved.setStatus(o.slug, st),
            ),
        ]),
        if (item.note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(item.note, style: TextStyle(fontSize: 14, color: s.ink2)),
        ],
      ]),
    );
  }
}

Future<void> editNote(BuildContext context, Opp o) async {
  final ctl = TextEditingController(text: app.saved[o.slug]?.note ?? '');
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Your note'),
      content: TextField(
        controller: ctl,
        autofocus: true,
        maxLines: 5,
        maxLength: 1000,
        decoration: const InputDecoration(hintText: 'Documents to prepare, questions to ask, who to contact…'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Save note')),
      ],
    ),
  );
  if (res != null) app.saved.setNote(o.slug, res);
}

class _LockCard extends StatelessWidget {
  final Opp o;
  const _LockCard(this.o);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final perks = [
      'The official application link',
      'Step-by-step how to apply${o.notes.isNotEmpty ? ' and SWABUD\'s tips' : ''}',
      'Cost, benefits and level',
      'Deadline reminders and your personal tracker',
    ];
    return Container(
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: s.surface,
        border: Border.all(color: lime.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.lock_outline_rounded, color: s.accent),
          const SizedBox(width: 10),
          Expanded(child: Text('Unlock how to apply', style: Theme.of(context).textTheme.titleLarge)),
        ]),
        const SizedBox(height: 8),
        Text('Create a free SWABUD account to see the full listing and keep track of it.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 10),
        for (final p in perks)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(Icons.check_rounded, size: 18, color: s.ok),
              const SizedBox(width: 8),
              Expanded(child: Text(p, style: TextStyle(fontSize: 14.5, color: s.ink))),
            ]),
          ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => openSignIn(context, signUp: true), child: const Text('Sign up free'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () => openSignIn(context), child: const Text('Sign in'))),
        ]),
      ]),
    );
  }
}

class _CalendarRow extends StatelessWidget {
  final Opp o;
  final bool member;
  const _CalendarRow(this.o, {required this.member});

  @override
  Widget build(BuildContext context) {
    if (!member || kIsWeb) return const SizedBox.shrink();
    final now = nowMs();
    final dl = sod(o.deadline), st = sod(o.start), en = sod(o.end.isNotEmpty ? o.end : o.start);
    final hasDl = dl != null && (eod(o.deadline) ?? 0) > now;
    final hasEv = st != null && en != null && (eod(o.end.isNotEmpty ? o.end : o.start) ?? 0) > now;
    if (!hasDl && !hasEv) return const SizedBox.shrink();
    DateTime local(int t) => DateTime.fromMillisecondsSinceEpoch(t);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Wrap(spacing: 10, runSpacing: 10, children: [
        if (hasDl)
          OutlinedButton.icon(
            icon: const Icon(Icons.alarm_add_rounded, size: 19),
            label: const Text('Add deadline to calendar'),
            onPressed: () => Add2Calendar.addEvent2Cal(Event(
              title: 'Deadline: ${o.title}',
              description: 'Apply before 11:59 PM Nepal time.\n${o.webUrl}',
              startDate: local(dl + 9 * 3600000),
              endDate: local(dl + 10 * 3600000),
            )),
          ),
        if (hasEv)
          OutlinedButton.icon(
            icon: const Icon(Icons.event_available_rounded, size: 19),
            label: const Text('Add event to calendar'),
            onPressed: () => Add2Calendar.addEvent2Cal(Event(
              title: o.title,
              description: '${o.organizer}\n${o.webUrl}',
              location: o.location,
              startDate: local(st),
              endDate: local(en + kDay - 60000),
              allDay: true,
            )),
          ),
      ]),
    );
  }
}

class _ApplyBar extends StatelessWidget {
  final Opp o;
  final String url;
  const _ApplyBar(this.o, {required this.url});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final member = app.account.signedIn;
    return Container(
      decoration: BoxDecoration(color: s.surface, border: Border(top: BorderSide(color: s.line))),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(children: [
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: app.data.clock,
            builder: (context, now, _) {
              final ph = phase(o, now);
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                StatusPill(ph, small: true),
                const SizedBox(height: 4),
                Text(countdownText(ph, now).isNotEmpty ? countdownText(ph, now) : whenLine(o),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s.ink2, fontFeatures: tabular)),
              ]);
            },
          ),
        ),
        const SizedBox(width: 12),
        member
            ? FilledButton.icon(
                onPressed: () => openLink(context, url),
                icon: const Icon(Icons.open_in_new_rounded, size: 19),
                label: Text(o.hasOfficialLink ? 'Apply on official site' : 'Open on SWABUD'),
              )
            : FilledButton.icon(
                onPressed: () => openSignIn(context),
                icon: const Icon(Icons.lock_outline_rounded, size: 19),
                label: const Text('Sign in to apply'),
              ),
      ]),
    );
  }
}

class _H extends StatelessWidget {
  final String t;
  const _H(this.t);
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 26, bottom: 8), child: Text(t, style: Theme.of(context).textTheme.titleLarge));
}

class _P extends StatelessWidget {
  final String t;
  const _P(this.t);
  @override
  Widget build(BuildContext context) => Text(t, style: TextStyle(fontSize: 15.5, height: 1.55, color: context.sw.ink2));
}

class _Step extends StatelessWidget {
  final int n;
  final String t;
  const _Step(this.n, this.t);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: s.accent.withValues(alpha: 0.14), shape: BoxShape.circle),
          child: Text('$n', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: s.accent)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: _P(t))),
      ]),
    );
  }
}

class _Note extends StatelessWidget {
  final String t;
  const _Note(this.t);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.info.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: s.info.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lightbulb_outline_rounded, size: 20, color: s.info),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: 'SWABUD note  ', style: TextStyle(fontWeight: FontWeight.w800, color: s.ink)),
            TextSpan(text: t),
          ]), style: TextStyle(fontSize: 14.5, height: 1.5, color: s.ink2)),
        ),
      ]),
    );
  }
}

class _Check extends StatelessWidget {
  final String t;
  const _Check(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_outline_rounded, size: 19, color: context.sw.ok)),
          const SizedBox(width: 10),
          Expanded(child: _P(t)),
        ]),
      );
}
