import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/saved.dart';
import '../data/status.dart';
import 'detail.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

const _tabs = ['saved', 'preparing', 'applied', 'result'];
const _tabLabels = ['Saved', 'Preparing', 'Applied', 'Results'];

String? _next(String status) => switch (status) {
      'saved' => 'preparing',
      'preparing' => 'applied',
      'applied' => 'result',
      _ => null,
    };

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> with SingleTickerProviderStateMixin {
  late final _tc = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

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
          List<(Opp, SavedItem)> inTab(String t) => all
              .where((x) => t == 'result' ? (x.$2.status == 'accepted' || x.$2.status == 'rejected') : x.$2.status == t)
              .toList();
          final groups = [for (final t in _tabs) inTab(t)];
          final soon = all.where((x) {
            final ph = phase(x.$1, now);
            return ph.v == 'Closes' && ph.t != null && ph.t! - now <= 7 * kDay && (x.$2.status == 'saved' || x.$2.status == 'preparing');
          }).length;
          return SafeArea(
            bottom: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text('Saved', style: display(32, color: s.ink)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Text(
                  all.isEmpty
                      ? 'Your applications, from saved to accepted'
                      : '${all.length} tracked${soon > 0 ? '  ·  $soon closing this week' : ''}',
                  style: txt(14, FontWeight.w700, soon > 0 ? s.crimson : s.muted, 1.2),
                ),
              ),
              if (!app.account.signedIn && all.isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                  decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Icon(Icons.phone_android_rounded, size: 20, color: s.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Saved on this phone only. Sign in to keep it on every device.',
                          style: txt(13.5, FontWeight.w600, s.ink2, 1.3)),
                    ),
                    TextButton(onPressed: () => openSignIn(context), child: const Text('Sign in')),
                  ]),
                ),
              if (all.isEmpty)
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.bookmark_add_rounded,
                        title: 'Nothing saved yet',
                        text: 'Tap the bookmark on any opportunity. We\'ll track it here and remind you before it closes.',
                        button: 'Find opportunities',
                        onButton: () => goTab(1),
                      ),
                    ),
                  ),
                )
              else ...[
                TabBar(
                  controller: _tc,
                  isScrollable: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tabs: [
                    for (var i = 0; i < 4; i++)
                      Tab(
                        height: 40,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_tabLabels[i]),
                          const SizedBox(width: 6),
                          Opacity(opacity: 0.6, child: Text('${groups[i].length}')),
                        ]),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: TabBarView(controller: _tc, children: [
                    for (var i = 0; i < 4; i++)
                      RefreshIndicator(
                        color: navy,
                        backgroundColor: lime,
                        onRefresh: () async {
                          await Future.wait([app.data.refresh(), app.saved.sync()]);
                        },
                        child: groups[i].isEmpty
                            ? ListView(children: [
                                EmptyState(
                                  icon: [Icons.bookmark_border_rounded, Icons.edit_note_rounded, Icons.send_rounded, Icons.emoji_events_outlined][i],
                                  title: ['Nothing waiting', 'Nothing in preparation', 'Nothing applied yet', 'No results yet'][i],
                                  text: [
                                    'Saved opportunities you haven\'t started appear here.',
                                    'Swipe a saved opportunity right when you start preparing it.',
                                    'Swipe right again once you\'ve sent your application.',
                                    'When you hear back, mark it Accepted or Not selected.',
                                  ][i],
                                ),
                              ])
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 24),
                                itemCount: groups[i].length + 1,
                                separatorBuilder: (_, j) => j == 0 ? const SizedBox.shrink() : const Divider(indent: 80, endIndent: 20),
                                itemBuilder: (context, j) => j == 0
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                                        child: Text(
                                          i < 3 ? 'Swipe right to move ahead, left to remove' : 'Swipe left to remove',
                                          style: txt(13, FontWeight.w600, s.muted, 1.2),
                                        ),
                                      )
                                    : _SwipeRow(groups[i][j - 1].$1, groups[i][j - 1].$2),
                              ),
                      ),
                  ]),
                ),
              ],
            ]),
          );
        },
      );
}

class _SwipeRow extends StatelessWidget {
  final Opp o;
  final SavedItem item;
  const _SwipeRow(this.o, this.item);

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final next = _next(item.status);
    Widget bg(Color c, IconData i, String t, Alignment a) => Container(
          color: c,
          alignment: a,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, color: Colors.white),
            const SizedBox(width: 10),
            Text(t, style: txt(15, FontWeight.w800, Colors.white, 1.2)),
          ]),
        );
    return Dismissible(
      key: ValueKey('${o.slug}-${item.status}'),
      direction: next == null ? DismissDirection.endToStart : DismissDirection.horizontal,
      background: next == null
          ? const SizedBox.shrink()
          : bg(Sw.passColors['scholarships']!, Icons.arrow_forward_rounded,
              next == 'result' ? 'Add result' : 'Move to ${stageLabels[next]}', Alignment.centerLeft),
      secondaryBackground: bg(s.crimson, Icons.delete_outline_rounded, 'Remove', Alignment.centerRight),
      confirmDismiss: (dir) async {
        tapFeedback();
        if (dir == DismissDirection.startToEnd && next != null) {
          final st = next == 'result' ? await pickResult(context) : next;
          if (st == null) return false;
          app.saved.setStatus(o.slug, st);
          if (context.mounted) toast(context, 'Moved to ${stageLabels[st]}');
          return true;
        }
        final prev = item.status;
        app.saved.toggle(o.slug);
        if (context.mounted) {
          toast(context, 'Removed', action: 'Undo', onAction: () {
            app.saved.toggle(o.slug);
            if (prev != 'saved') app.saved.setStatus(o.slug, prev);
          });
        }
        return true;
      },
      child: _TrackRow(o, item),
    );
  }
}

class _TrackRow extends StatelessWidget {
  final Opp o;
  final SavedItem item;
  const _TrackRow(this.o, this.item);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final now = app.data.clock.value;
    final ph = phase(o, now);
    final result = item.status == 'accepted' || item.status == 'rejected';
    return Material(
      color: s.bg,
      child: InkWell(
        onTap: () => openOpp(context, o),
        onLongPress: () => _menu(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CatTile(o.category),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(16, FontWeight.w700, s.ink, 1.28)),
                const SizedBox(height: 3),
                Text(o.organizer, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13.5, FontWeight.w500, s.muted, 1.3)),
                const SizedBox(height: 8),
                if (result)
                  Tag(item.status == 'accepted' ? 'Accepted' : 'Not selected', item.status == 'accepted' ? s.ok : s.muted)
                else
                  StatusLine(ph, now, size: 13),
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(Icons.sticky_note_2_outlined, size: 15, color: s.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(item.note,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13, FontWeight.w500, s.ink2, 1.3)),
                    ),
                  ]),
                ],
              ]),
            ),
            IconButton(
              tooltip: 'More',
              icon: Icon(Icons.more_vert_rounded, color: s.muted),
              onPressed: () => _menu(context),
            ),
          ]),
        ),
      ),
    );
  }

  void _menu(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) {
          final s = ctx.sw;
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(19, w: FontWeight.w700, color: s.ink)),
              ),
              for (final st in trackerStages)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: Icon(item.status == st ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: item.status == st ? s.accent : s.muted),
                  title: Text(stageLabels[st]!),
                  onTap: () {
                    Navigator.pop(ctx);
                    app.saved.setStatus(o.slug, st);
                  },
                ),
              const Divider(),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(item.note.isEmpty ? 'Add a note' : 'Edit note'),
                onTap: () {
                  Navigator.pop(ctx);
                  editNote(context, o);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Icon(Icons.delete_outline_rounded, color: s.crimson),
                title: Text('Remove', style: TextStyle(color: s.crimson)),
                onTap: () {
                  Navigator.pop(ctx);
                  app.saved.toggle(o.slug);
                },
              ),
              const SizedBox(height: 8),
            ]),
          );
        },
      );
}
