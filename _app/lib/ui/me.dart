import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/status.dart';
import 'auth.dart';
import 'forms.dart';
import 'info.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

const appVersion = '1.0.1';

String placeLabel(Feed? f, String k) => switch (k) {
      '' || 'anywhere' => 'Anywhere',
      'valley' => 'Kathmandu valley',
      'outside' => 'Outside the valley',
      _ => '${f?.provinces.firstWhere((p) => p.id == k, orElse: () => Province(k, k)).name ?? k} Province',
    };

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.account, app.settings, app.saved, app.data]),
        builder: (context, _) {
          final s = context.sw;
          final acc = app.account;
          final f = app.data.feed;
          final ints = app.settings.interests;
          return SafeArea(
            bottom: false,
            child: ListView(padding: const EdgeInsets.only(bottom: 36), children: [
              if (acc.signedIn) const _Profile() else const _Guest(),
              const _Label('Your SWABUD'),
              Group([
                GroupTile(Icons.bookmark_rounded, 'Saved and progress', value: '${app.saved.items.length}', onTap: () => goTab(2)),
                GroupTile(Icons.interests_rounded, 'Interests',
                    value: ints.isEmpty ? 'All' : ints.map((x) => f?.cat(x).short ?? x).join(', '),
                    onTap: () => pickInterests(context)),
                GroupTile(Icons.near_me_rounded, 'Where you can join from',
                    value: placeLabel(f, app.settings.place), onTap: () => pickPlace(context)),
                if (acc.signedIn)
                  GroupTile(Icons.badge_rounded, 'Edit profile', onTap: () => push(context, const EditProfileScreen())),
                GroupTile(Icons.add_task_rounded, 'Suggest an opportunity', onTap: () => push(context, const SuggestScreen())),
              ]),
              const _Label('Settings'),
              Group([
                GroupTile(
                  Icons.notifications_rounded,
                  'Deadline reminders',
                  subtitle: '3 days and 1 day before saved ones close',
                  trailing: Switch(
                    value: app.settings.reminders,
                    onChanged: (v) async {
                      app.settings.setReminders(v);
                      if (v) await app.reminders.requestPermission();
                    },
                  ),
                ),
                GroupTile(Icons.contrast_rounded, 'Appearance',
                    value: switch (app.settings.theme) { 'light' => 'Light', 'dark' => 'Dark', _ => 'Same as phone' },
                    onTap: () => _pickTheme(context)),
                GroupTile(Icons.sync_rounded, 'Update listings',
                    value: app.data.refreshing
                        ? 'Updating…'
                        : (app.data.updatedAt == null ? '' : fmtT(app.data.updatedAt!.millisecondsSinceEpoch, year: false)),
                    onTap: () async {
                      final ok = await app.data.refresh();
                      if (context.mounted) toast(context, ok ? 'Listings are up to date' : 'You\'re offline. Try again when connected.');
                    }),
              ]),
              const _Label('SWABUD'),
              Group([
                GroupTile(Icons.favorite_rounded, 'About SWABUD', onTap: () => push(context, const AboutScreen())),
                GroupTile(Icons.verified_rounded, 'How we verify listings',
                    onTap: () => openPage(context, 'editorial-policy', 'How we verify listings')),
                GroupTile(Icons.chat_bubble_rounded, 'Contact us', onTap: () => push(context, const ContactScreen())),
                for (final so in f?.social ?? const <MapEntry<String, String>>[])
                  GroupTile(_socialIcon(so.key), so.key, external: true, onTap: () => openSocial(context, so.value, so.key)),
              ]),
              const _Label('Legal'),
              Group([
                GroupTile(Icons.privacy_tip_rounded, 'Privacy policy', onTap: () => openPage(context, 'privacy', 'Privacy policy')),
                GroupTile(Icons.gavel_rounded, 'Terms of use', onTap: () => openPage(context, 'terms', 'Terms of use')),
                if (acc.signedIn)
                  GroupTile(Icons.person_remove_rounded, 'Request account deletion',
                      iconColor: s.crimson, titleColor: s.crimson, onTap: () => requestDeletion(context)),
              ]),
              if (acc.signedIn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: const Text('Sign out'),
                    onPressed: () async {
                      await app.account.signOut();
                      if (context.mounted) toast(context, 'Signed out. Your saved list stays on this phone.');
                    },
                  ),
                ),
              const SizedBox(height: 30),
              Center(child: Opacity(opacity: 0.6, child: SwLogo(height: 16))),
              const SizedBox(height: 8),
              Center(child: Text('Version $appVersion', style: txt(12.5, FontWeight.w600, s.muted))),
            ]),
          );
        },
      );

  IconData _socialIcon(String name) => switch (name.toLowerCase()) {
        'instagram' => Icons.camera_alt_rounded,
        'facebook' => Icons.thumb_up_alt_rounded,
        'linkedin' => Icons.work_rounded,
        'youtube' => Icons.play_circle_rounded,
        'tiktok' => Icons.music_note_rounded,
        _ => Icons.public_rounded,
      };

  void _pickTheme(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: RadioGroup<String>(
            groupValue: app.settings.theme,
            onChanged: (v) {
              if (v != null) app.settings.setTheme(v);
              Navigator.pop(ctx);
            },
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Appearance', style: display(22, w: FontWeight.w700, color: ctx.sw.ink)),
              ),
              for (final (v, l) in const [('system', 'Same as phone'), ('dark', 'Dark'), ('light', 'Light')])
                RadioListTile<String>(value: v, title: Text(l)),
              const SizedBox(height: 12),
            ]),
          ),
        ),
      );
}

Future<void> pickInterests(BuildContext context) async {
  final f = app.data.feed;
  if (f == null) return;
  final sel = {...app.settings.interests};
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your interests', style: display(22, w: FontWeight.w700, color: ctx.sw.ink)),
            const SizedBox(height: 4),
            Text('Home shows these first. Pick none to see everything.', style: txt(14.5, FontWeight.w500, ctx.sw.muted)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in f.categories)
                FilterChip(
                  avatar: Icon(catIcon(c.icon), size: 18, color: sel.contains(c.id) ? null : ctx.sw.cat(c.id)),
                  label: Text(c.short),
                  selected: sel.contains(c.id),
                  onSelected: (v) => set(() => v ? sel.add(c.id) : sel.remove(c.id)),
                ),
            ]),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  app.settings.setInterests([for (final c in f.categories) if (sel.contains(c.id)) c.id]);
                  Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}

Future<void> pickPlace(BuildContext context) async {
  final f = app.data.feed;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, sc) => RadioGroup<String>(
        groupValue: app.settings.place,
        onChanged: (v) {
          if (v != null) app.settings.setPlace(v);
          Navigator.pop(ctx);
        },
        child: ListView(controller: sc, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('Where can you join from?', style: display(22, w: FontWeight.w700, color: ctx.sw.ink)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Online opportunities always show too.', style: txt(14.5, FontWeight.w500, ctx.sw.muted)),
          ),
          for (final k in ['', 'valley', 'outside', for (final p in f?.provinces ?? const <Province>[]) p.id])
            RadioListTile<String>(value: k, title: Text(placeLabel(f, k))),
        ]),
      ),
    ),
  );
}

class _Label extends StatelessWidget {
  final String t;
  const _Label(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 26, 20, 8),
        child: Text(t, style: txt(14, FontWeight.w700, context.sw.muted, 1.2)),
      );
}

class _Profile extends StatelessWidget {
  const _Profile();
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final acc = app.account;
    final p = acc.profile ?? const {};
    final sub = [p['programme'], p['college'], p['city']].where((x) => x is String && x.trim().isNotEmpty).join(' · ');
    final since = acc.memberSince;
    final items = app.saved.items.values;
    final applied = items.where((x) => x.status == 'applied' || x.status == 'accepted' || x.status == 'rejected').length;
    final accepted = items.where((x) => x.status == 'accepted').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Avatar(size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(acc.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: display(25, color: s.ink, height: 1.1)),
              const SizedBox(height: 4),
              Text(acc.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(14, FontWeight.w500, s.muted)),
              if (since != null)
                Text('Member since ${fmtT(since.millisecondsSinceEpoch).split(' ').skip(1).join(' ')}',
                    style: txt(13, FontWeight.w600, s.accent, 1.4)),
            ]),
          ),
        ]),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(sub, style: txt(14.5, FontWeight.w600, s.ink2, 1.4)),
        ],
        const SizedBox(height: 18),
        Row(children: [
          _StatTile('${items.length}', 'Saved'),
          const SizedBox(width: 10),
          _StatTile('$applied', 'Applied'),
          const SizedBox(width: 10),
          _StatTile('$accepted', 'Accepted'),
        ]),
        if (app.saved.syncing) ...[
          const SizedBox(height: 12),
          Row(children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 8),
            Text('Syncing your saved list…', style: txt(13, FontWeight.w600, s.muted)),
          ]),
        ],
      ]),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String n, l;
  const _StatTile(this.n, this.l);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n, style: display(26, color: s.ink, height: 1).copyWith(fontFeatures: tabular)),
          const SizedBox(height: 4),
          Text(l, style: txt(13, FontWeight.w700, s.muted, 1.2)),
        ]),
      ),
    );
  }
}

class _Guest extends StatelessWidget {
  const _Guest();
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final fg = s.dark ? navy : Colors.white;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: s.dark ? lime : navy, borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Join SWABUD', style: display(27, color: fg)),
        const SizedBox(height: 6),
        Text('Free. See official links and how to apply, get deadline reminders, and keep your saved list on every device.',
            style: txt(15, FontWeight.w600, fg.withValues(alpha: 0.8), 1.45)),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: s.dark ? navy : lime, foregroundColor: s.dark ? Colors.white : navy),
              onPressed: () => openSignIn(context, signUp: true),
              child: const Text('Create account'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: fg, side: BorderSide(color: fg.withValues(alpha: 0.4))),
              onPressed: () => openSignIn(context),
              child: const Text('Sign in'),
            ),
          ),
        ]),
      ]),
    );
  }
}
