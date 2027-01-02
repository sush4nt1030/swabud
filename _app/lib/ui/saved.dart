import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/saved.dart';
import '../data/status.dart';
import 'detail.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  String _stage = 'all';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.saved, app.account, app.data, app.data.clock]),
        builder: (context, _) {
          final s = context.sw;
          final f = app.data.feed;
          final now = app.data.clock.value;
          final all = [
            for (final it in app.saved.items.values)
              if (f?.bySlug[it.slug] != null) (f!.bySlug[it.slug]!, it),
          ]..sort((a, b) => compareOpps(a.$1, b.$1, now));
          int count(String st) => all.where((x) => x.$2.status == st).length;
          final shown = _stage == 'all' ? all : all.where((x) => x.$2.status == _stage).toList();
          final soon = all.where((x) {
            final ph = phase(x.$1, now);
            return ph.v == 'Closes' && ph.t != null && ph.t! - now <= 7 * kDay && (x.$2.status == 'saved' || x.$2.status == 'preparing');
          }).length;
          return SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: navy,
              backgroundColor: lime,
              onRefresh: () async {
                await Future.wait([app.data.refresh(), app.saved.sync()]);
              },
              child: CustomScrollView(slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 0, 0),
                    child: Row(children: [
                      Expanded(child: Text('Saved', style: display(28, color: s.ink))),
                      const AccountAction(),
                    ]),
                  ),
                ),
                if (!app.account.signedIn && all.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: s.line)),
                      child: Row(children: [
                        Icon(Icons.phone_android_rounded, size: 20, color: s.muted),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text('Saved on this phone only. Sign in to keep your list on every device.',
                                style: TextStyle(fontSize: 13.5, color: s.ink2))),
                        TextButton(onPressed: () => openSignIn(context), child: const Text('Sign in')),
                      ]),
                    ),
                  ),
                if (all.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Row(children: [
                        _Stat('${all.length}', 'saved', s.ink),
                        const SizedBox(width: 10),
                        _Stat('$soon', 'closing this week', soon > 0 ? s.crimson : s.ink),
                        const SizedBox(width: 10),
                        _Stat('${count('applied') + count('accepted')}', 'applied', s.ok),
                      ]),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 54,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        children: [
                          for (final st in ['all', ...trackerStages])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                showCheckmark: false,
                                selected: _stage == st,
                                side: BorderSide(color: _stage == st ? s.accent : s.lineStrong),
                                label: Text('${st == 'all' ? 'All' : stageLabels[st]}  ${st == 'all' ? all.length : count(st)}'),
                                onSelected: (_) => setState(() => _stage = st),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (all.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: EmptyState(
                        icon: Icons.bookmark_border_rounded,
                        title: 'Save opportunities you like',
                        text: 'Tap the bookmark on any listing. We\'ll keep them here, track your progress and remind you before they close.',
                        button: 'Explore opportunities',
                        onButton: () => goTab(1),
                      ),
                    ),
                  )
                else if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Nothing at this stage yet.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    sliver: SliverList.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) => _TrackRow(shown[i].$1, shown[i].$2, now),
                    ),
                  ),
              ]),
            ),
          );
        },
      );
}

class _Stat extends StatelessWidget {
  final String n, l;
  final Color c;
  const _Stat(this.n, this.l, this.c);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: s.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n, style: display(24, color: c)),
          const SizedBox(height: 2),
          Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: s.muted)),
        ]),
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  final Opp o;
  final SavedItem it;
  final int now;
  const _TrackRow(this.o, this.it, this.now);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final ph = phase(o, now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => openOpp(context, o),
          child: Ink(
            decoration: cardBox(context, cat: o.category),
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CatBadge(o.category, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(15.5, w: FontWeight.w700, color: s.ink, height: 1.25)),
                    const SizedBox(height: 3),
                    Text(o.organizer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: s.muted)),
                    const SizedBox(height: 8),
                    Row(children: [
                      StatusPill(ph, small: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(countdownText(ph, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: ph.s == 'closing' ? s.crimson : s.ink2,
                                fontFeatures: tabular)),
                      ),
                    ]),
                  ]),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Icons.more_vert_rounded, color: s.muted),
                  onSelected: (v) {
                    if (v == 'note') editNote(context, o);
                    if (v == 'remove') toggleSave(context, o);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'note', child: Text(it.note.isEmpty ? 'Add a note' : 'Edit note')),
                    const PopupMenuItem(value: 'remove', child: Text('Remove from saved')),
                  ],
                ),
              ]),
              if (it.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(52, 10, 10, 0),
                  child: Text(it.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: s.ink2, fontStyle: FontStyle.italic)),
                ),
              const SizedBox(height: 10),
              _StageBar(o.slug, it.status),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Progress through saved, preparing, applied, then a result.
class _StageBar extends StatelessWidget {
  final String slug, status;
  const _StageBar(this.slug, this.status);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    const steps = ['saved', 'preparing', 'applied'];
    final done = status == 'accepted' || status == 'rejected';
    final idx = done ? 3 : steps.indexOf(status);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Row(children: [
        for (final (i, st) in steps.indexed) ...[
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => app.saved.setStatus(slug, st),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    height: 5,
                    decoration: BoxDecoration(color: i <= idx ? s.accent : s.line, borderRadius: BorderRadius.circular(9)),
                  ),
                  const SizedBox(height: 5),
                  Text(stageLabels[st]!,
                      style: TextStyle(fontSize: 11.5, fontWeight: i == idx ? FontWeight.w800 : FontWeight.w500, color: i <= idx ? s.ink : s.muted)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _result(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: status == 'accepted' ? s.ok : (status == 'rejected' ? s.muted : s.line),
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                const SizedBox(height: 5),
                Text(done ? stageLabels[status]! : 'Result',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: done ? FontWeight.w800 : FontWeight.w500,
                        color: status == 'accepted' ? s.ok : (done ? s.ink : s.muted))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  void _result(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('How did it go?', style: Theme.of(ctx).textTheme.headlineSmall),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.celebration_outlined, color: ctx.sw.ok),
              title: const Text('Accepted'),
              onTap: () {
                Navigator.pop(ctx);
                app.saved.setStatus(slug, 'accepted');
              },
            ),
            ListTile(
              leading: Icon(Icons.refresh_rounded, color: ctx.sw.muted),
              title: const Text('Not selected this time'),
              onTap: () {
                Navigator.pop(ctx);
                app.saved.setStatus(slug, 'rejected');
              },
            ),
            const SizedBox(height: 12),
          ]),
        ),
      );
}
