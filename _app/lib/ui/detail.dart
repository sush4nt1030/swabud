import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/nepali_date.dart';
import '../data/saved.dart';
import '../data/status.dart';
import 'forms.dart';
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
    final c = s.pass(o.category);
    final related = [
      ...f.listings.where((x) => x.category == o.category && x.slug != o.slug && !phase(x).isClosed),
    ].take(4).toList();
    final item = app.saved[o.slug];
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: 250 + top,
          backgroundColor: Color.lerp(c, Colors.black, 0.3),
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
          title: _CollapsedTitle(o.title),
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => SharePlus.instance.share(ShareParams(
                text: '${o.title} (${o.organizer})\n${whenLine(o)}\n${o.webUrl}',
                subject: o.title,
              )),
            ),
            SaveButton(o, color: Colors.white),
            const SizedBox(width: 4),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            stretchModes: const [StretchMode.zoomBackground],
            background: _Hero(o),
          ),
        ),
        SliverToBoxAdapter(child: _Stub(o)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          sliver: SliverList.list(children: [
            Text(o.summary, style: txt(16.5, FontWeight.w500, s.ink, 1.55)),
          ]),
        ),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 12), child: _Facts(o, member: member))),
        if (item != null) SliverToBoxAdapter(child: _Tracker(o, item)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverList.list(children: [
            if (o.who.isNotEmpty) ...[const _H('Who can apply'), _P(o.who)],
            if (o.dates.isNotEmpty) ...[const _H('Dates'), _P(o.dates)],
            if (member) ...[
              if (o.steps.isNotEmpty) ...[
                const _H('How to apply'),
                for (final (i, st) in o.steps.indexed) _Step(i + 1, st, last: i == o.steps.length - 1),
              ],
              if (o.notes.isNotEmpty) _Note(o.notes),
              if (o.cost.isNotEmpty || o.benefits.isNotEmpty) ...[
                const _H('Cost and what you get'),
                if (o.cost.isNotEmpty) _KV('Cost', o.cost),
                if (o.benefits.isNotEmpty) _KV('You get', o.benefits),
              ],
              _CalendarRow(o),
            ] else
              _LockCard(o),
            const _H('Before you apply'),
            for (final t in const [
              'Open the official page and confirm the dates in Nepal time.',
              'Read the eligibility rules in full, including age and country.',
              'Never pay an agent or a third party to apply. Official programmes say clearly if there is a fee.',
              'Save a copy of your application and any confirmation email.',
            ])
              _Check(t),
            const SizedBox(height: 14),
            Row(children: [
              Icon(Icons.verified_rounded, size: 18, color: s.ok),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  o.verified.isNotEmpty ? 'Checked at the source on ${fmtIso(o.verified)}' : 'General listing, not individually dated',
                  style: txt(13.5, FontWeight.w600, s.muted, 1.3),
                ),
              ),
              TextButton.icon(
                onPressed: () => showReportSheet(context, o),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Report'),
              ),
            ]),
          ]),
        ),
        if (related.isNotEmpty) ...[
          SectionHead('More ${f.cat(o.category).short.toLowerCase()}', padding: const EdgeInsets.fromLTRB(20, 4, 10, 4))
              .toSliver(),
          SliverToBoxAdapter(child: RowList(related)),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ]),
      bottomNavigationBar: _ApplyBar(o, url: _applyUrl),
    );
  }
}

extension on Widget {
  Widget toSliver() => SliverToBoxAdapter(child: this);
}

/// The app bar title, shown once the coloured header has scrolled away.
class _CollapsedTitle extends StatelessWidget {
  final String t;
  const _CollapsedTitle(this.t);
  @override
  Widget build(BuildContext context) {
    final st = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    var shown = 1.0;
    if (st != null && st.maxExtent > st.minExtent) {
      final left = (st.currentExtent - st.minExtent) / (st.maxExtent - st.minExtent);
      shown = (1 - left * 3).clamp(0.0, 1.0);
    }
    return Opacity(
      opacity: shown,
      child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(17, FontWeight.w700, Colors.white, 1.2)),
    );
  }
}

class _Hero extends StatelessWidget {
  final Opp o;
  const _Hero(this.o);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final c = s.pass(o.category);
    final f = app.data.feed!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(c, Colors.white, 0.06)!, Color.lerp(c, Colors.black, 0.42)!],
        ),
      ),
      child: Stack(children: [
        Positioned(
          right: -40,
          bottom: -30,
          child: Icon(catIconFor(o.category), size: 230, color: Colors.white.withValues(alpha: 0.08)),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 24,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(catIconFor(o.category), size: 15, color: Colors.white),
                const SizedBox(width: 6),
                Text(f.cat(o.category).short, style: txt(13, FontWeight.w800, Colors.white, 1.2)),
              ]),
            ),
            const SizedBox(height: 14),
            Text(o.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: display(27, color: Colors.white, height: 1.12)),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.apartment_rounded, size: 17, color: Colors.white.withValues(alpha: 0.8)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(o.organizer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: txt(14.5, FontWeight.w600, Colors.white.withValues(alpha: 0.85), 1.2)),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// The countdown, torn off the header like a ticket stub.
class _Stub extends StatelessWidget {
  final Opp o;
  const _Stub(this.o);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: app.data.clock,
        builder: (context, now, _) {
          final s = context.sw;
          final ph = phase(o, now);
          final t = ph.t;
          final (dateAd, dateBs) = passDate(o, ph);
          Widget unit(int n, String l) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(n.toString().padLeft(2, '0'), style: display(34, color: s.ink, height: 1).copyWith(fontFeatures: tabular)),
                const SizedBox(width: 3),
                Text(l, style: txt(14, FontWeight.w800, s.muted, 1)),
              ]);
          return Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: BoxDecoration(
                color: s.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: s.status(ph.s), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(ph.label, style: txt(13.5, FontWeight.w800, s.status(ph.s), 1.2)),
                  const Spacer(),
                  if (t != null) Text('${ph.v} in', style: txt(13, FontWeight.w700, s.muted, 1.2)),
                ]),
                const SizedBox(height: 12),
                if (t != null && t > now)
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    unit((t - now) ~/ kDay, 'd'),
                    const SizedBox(width: 12),
                    unit((t - now) % kDay ~/ 3600000, 'h'),
                    const SizedBox(width: 12),
                    unit((t - now) % 3600000 ~/ 60000, 'm'),
                    const Spacer(),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(dateAd, style: txt(14, FontWeight.w800, s.ink, 1.2)),
                      if (dateBs.isNotEmpty) Text(dateBs, style: txt(13, FontWeight.w600, s.accent, 1.35)),
                    ]),
                  ])
                else
                  Text(ph.done.isNotEmpty ? ph.done : whenLine(o), style: txt(16, FontWeight.w700, s.ink, 1.35)),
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
    final bsEvent = o.start.isNotEmpty ? bsRange(o.start, o.end.isNotEmpty ? o.end : o.start) : '';
    final rows = <(IconData, String, String)>[
      (Icons.event_rounded, 'When', whenLine(o).isNotEmpty ? whenLine(o) : o.dates),
      if (bsEvent.isNotEmpty) (Icons.calendar_month_rounded, 'Dates in B.S.', bsEvent),
      (Icons.place_rounded, 'Format and place', [o.mode, o.location].where((x) => x.isNotEmpty).join(' · ')),
      if (o.pay.isNotEmpty) (Icons.payments_rounded, 'Pay', o.pay == 'Paid' ? 'Paid' : 'Unpaid'),
      if (member && o.cost.isNotEmpty) (Icons.sell_rounded, 'Cost', o.cost),
      if (member && o.level.isNotEmpty) (Icons.school_rounded, 'Level', o.level),
    ];
    return Group([
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(r.$1, size: 22, color: s.cat(o.category)),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.$2, style: txt(12.5, FontWeight.w700, s.muted, 1.2)),
                const SizedBox(height: 3),
                Text(r.$3, style: txt(15.5, FontWeight.w600, s.ink, 1.4)),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

/// Where this application stands: Saved, Preparing, Applied, Result.
class _Tracker extends StatelessWidget {
  final Opp o;
  final SavedItem item;
  const _Tracker(this.o, this.item);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    const steps = ['saved', 'preparing', 'applied', 'result'];
    final cur = switch (item.status) { 'accepted' || 'rejected' => 3, 'applied' => 2, 'preparing' => 1, _ => 0 };
    final resultLabel = switch (item.status) { 'accepted' => 'Accepted', 'rejected' => 'Not selected', _ => 'Result' };
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Your progress', style: display(18, w: FontWeight.w700, color: s.ink))),
          TextButton.icon(
            onPressed: () => editNote(context, o),
            icon: const Icon(Icons.edit_note_rounded, size: 20),
            label: Text(item.note.isEmpty ? 'Add note' : 'Edit note'),
          ),
        ]),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 22),
                    decoration: BoxDecoration(color: i <= cur ? s.accent : s.line, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              GestureDetector(
                onTap: () async {
                  tapFeedback();
                  if (i < 3) {
                    app.saved.setStatus(o.slug, steps[i]);
                  } else {
                    final r = await pickResult(context);
                    if (r != null) app.saved.setStatus(o.slug, r);
                  }
                },
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: i <= cur ? (i == 3 && item.status == 'rejected' ? s.muted : s.accent) : s.surface2,
                      shape: BoxShape.circle,
                      border: Border.all(color: i <= cur ? Colors.transparent : s.lineStrong, width: 1.5),
                    ),
                    child: Icon(
                      i < cur || (i == 3 && cur == 3)
                          ? (i == 3 && item.status == 'rejected' ? Icons.close_rounded : Icons.check_rounded)
                          : (i == cur ? Icons.circle : null),
                      size: i == cur && i < 3 ? 10 : 18,
                      color: s.dark ? navy : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(i == 3 ? resultLabel : stageLabels[steps[i]]!,
                      style: txt(12, i == cur ? FontWeight.w800 : FontWeight.w600, i == cur ? s.ink : s.muted, 1.2)),
                ]),
              ),
            ],
          ]),
        ),
        if (item.note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(item.note, style: txt(14.5, FontWeight.w500, s.ink2, 1.45)),
          ),
        ],
      ]),
    );
  }
}

Future<String?> pickResult(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('How did it go?', style: display(22, w: FontWeight.w700, color: ctx.sw.ink)),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(Icons.celebration_rounded, color: ctx.sw.ok),
            title: const Text('Accepted'),
            onTap: () => Navigator.pop(ctx, 'accepted'),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(Icons.do_not_disturb_on_outlined, color: ctx.sw.muted),
            title: const Text('Not selected this time'),
            onTap: () => Navigator.pop(ctx, 'rejected'),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );

Future<void> editNote(BuildContext context, Opp o) async {
  final ctl = TextEditingController(text: app.saved[o.slug]?.note ?? '');
  final res = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your note', style: display(22, w: FontWeight.w700, color: ctx.sw.ink)),
        const SizedBox(height: 12),
        TextField(
          controller: ctl,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Documents to prepare, questions to ask, who to contact…'),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Save note')),
        ),
      ]),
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
      'Deadline reminders and your progress tracker',
    ];
    return Container(
      margin: const EdgeInsets.only(top: 24),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: s.surface),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          color: s.dark ? lime : navy,
          child: Row(children: [
            Icon(Icons.lock_open_rounded, color: s.dark ? navy : lime),
            const SizedBox(width: 10),
            Expanded(
              child: Text('See how to apply, free',
                  style: display(19, w: FontWeight.w700, color: s.dark ? navy : Colors.white)),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in perks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Icon(Icons.check_circle_rounded, size: 19, color: s.ok),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p, style: txt(15, FontWeight.w600, s.ink, 1.35))),
                ]),
              ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => openSignIn(context, signUp: true), child: const Text('Create account'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: () => openSignIn(context), child: const Text('Sign in'))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _CalendarRow extends StatelessWidget {
  final Opp o;
  const _CalendarRow(this.o);

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();
    final now = nowMs();
    final dl = sod(o.deadline), st = sod(o.start), en = sod(o.end.isNotEmpty ? o.end : o.start);
    final hasDl = dl != null && (eod(o.deadline) ?? 0) > now;
    final hasEv = st != null && en != null && (eod(o.end.isNotEmpty ? o.end : o.start) ?? 0) > now;
    if (!hasDl && !hasEv) return const SizedBox.shrink();
    DateTime local(int t) => DateTime.fromMillisecondsSinceEpoch(t);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Group(margin: EdgeInsets.zero, [
        if (hasDl)
          GroupTile(
            Icons.alarm_add_rounded,
            'Add deadline to my calendar',
            onTap: () => Add2Calendar.addEvent2Cal(Event(
              title: 'Deadline: ${o.title}',
              description: 'Apply before 11:59 PM Nepal time.\n${o.webUrl}',
              startDate: local(dl + 9 * 3600000),
              endDate: local(dl + 10 * 3600000),
            )),
          ),
        if (hasEv)
          GroupTile(
            Icons.event_available_rounded,
            'Add the event to my calendar',
            onTap: () => Add2Calendar.addEvent2Cal(Event(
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
        ListenableBuilder(
          listenable: app.saved,
          builder: (context, _) {
            final on = app.saved.isSaved(o.slug);
            return SizedBox(
              width: 54,
              height: 54,
              child: IconButton.filledTonal(
                tooltip: on ? 'Remove from saved' : 'Save',
                style: IconButton.styleFrom(
                  backgroundColor: s.surface2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => toggleSave(context, o),
                icon: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_add_outlined, color: on ? s.accent : s.ink),
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        Expanded(
          child: member
              ? FilledButton.icon(
                  onPressed: () => openLink(context, url, title: o.organizer),
                  icon: const Icon(Icons.arrow_outward_rounded, size: 20),
                  label: Text(o.hasOfficialLink ? 'Apply on official site' : 'Open application'),
                )
              : FilledButton.icon(
                  onPressed: () => openSignIn(context),
                  icon: const Icon(Icons.lock_outline_rounded, size: 19),
                  label: const Text('Sign in to apply'),
                ),
        ),
      ]),
    );
  }
}

class _H extends StatelessWidget {
  final String t;
  const _H(this.t);
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Text(t, style: display(20, w: FontWeight.w700, color: context.sw.ink)));
}

class _P extends StatelessWidget {
  final String t;
  const _P(this.t);
  @override
  Widget build(BuildContext context) => Text(t, style: txt(15.5, FontWeight.w400, context.sw.ink2, 1.6));
}

class _KV extends StatelessWidget {
  final String k, v;
  const _KV(this.k, this.v);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: txt(13, FontWeight.w700, context.sw.muted, 1.2)),
          const SizedBox(height: 3),
          _P(v),
        ]),
      );
}

class _Step extends StatelessWidget {
  final int n;
  final String t;
  final bool last;
  const _Step(this.n, this.t, {this.last = false});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: s.dark ? lime : navy, shape: BoxShape.circle),
            child: Text('$n', style: txt(13.5, FontWeight.w800, s.dark ? navy : Colors.white, 1)),
          ),
          if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: s.line)),
        ]),
        const SizedBox(width: 14),
        Expanded(child: Padding(padding: EdgeInsets.only(top: 3, bottom: last ? 0 : 16), child: _P(t))),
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
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: s.info.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(18)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.tips_and_updates_rounded, size: 21, color: s.info),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
              TextSpan(children: [
                TextSpan(text: 'SWABUD tip  ', style: TextStyle(fontWeight: FontWeight.w800, color: s.ink)),
                TextSpan(text: t),
              ]),
              style: txt(14.5, FontWeight.w500, s.ink2, 1.5)),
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
