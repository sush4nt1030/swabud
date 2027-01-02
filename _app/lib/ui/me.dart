import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/status.dart';
import 'auth.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

const appVersion = '1.0.0';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.account, app.settings, app.saved, app.data]),
        builder: (context, _) {
          final s = context.sw;
          final acc = app.account;
          final f = app.data.feed;
          return SafeArea(
            bottom: false,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 32), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 0, 14),
                child: Text('Me', style: display(28, color: s.ink)),
              ),
              if (acc.signedIn) const _ProfileCard() else const _GuestCard(),
              _Group('Your SWABUD', [
                _Row(Icons.bookmark_border_rounded, 'Saved and tracker', trailing: '${app.saved.items.length}', onTap: () => goTab(2)),
                if (acc.signedIn)
                  _Row(Icons.edit_outlined, 'Edit profile',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen()))),
              ]),
              _Group('Settings', [
                _SwitchRow(
                  Icons.notifications_none_rounded,
                  'Deadline reminders',
                  '3 days and 1 day before saved opportunities close',
                  app.settings.reminders,
                  (v) async {
                    app.settings.setReminders(v);
                    if (v) await app.reminders.requestPermission();
                  },
                ),
                _Row(Icons.dark_mode_outlined, 'Appearance',
                    trailing: switch (app.settings.theme) { 'light' => 'Light', 'system' => 'Same as phone', _ => 'Dark' },
                    onTap: () => _pickTheme(context)),
                _Row(Icons.sync_rounded, 'Update listings',
                    trailing: app.data.refreshing
                        ? 'Updating…'
                        : (app.data.updatedAt == null ? '' : fmtT(app.data.updatedAt!.millisecondsSinceEpoch, year: false)),
                    onTap: () async {
                      final ok = await app.data.refresh();
                      if (context.mounted) toast(context, ok ? 'Listings are up to date' : 'You\'re offline. Try again when connected.');
                    }),
              ]),
              _Group('SWABUD', [
                _Row(Icons.favorite_border_rounded, 'About SWABUD', onTap: () => _page(context, const AboutScreen())),
                _Row(Icons.verified_outlined, 'How we verify listings', onTap: () => _page(context, const VerifyPolicyScreen())),
                _Row(Icons.mail_outline_rounded, 'Contact us', trailing: f?.email ?? '',
                    onTap: () => openEmail(context, subject: 'Hello from the SWABUD app')),
                for (final so in f?.social ?? const <MapEntry<String, String>>[])
                  _Row(Icons.public_rounded, so.key, external: true, onTap: () => openLink(context, so.value, external: true)),
              ]),
              _Group('Legal', [
                _Row(Icons.privacy_tip_outlined, 'Privacy policy', onTap: () => openLink(context, 'https://www.swabud.tech/privacy.html')),
                _Row(Icons.description_outlined, 'Terms of use', onTap: () => openLink(context, 'https://www.swabud.tech/terms.html')),
                if (acc.signedIn)
                  _Row(Icons.person_remove_outlined, 'Request account deletion', danger: true, onTap: () => _delete(context)),
              ]),
              if (acc.signedIn)
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: const Text('Sign out'),
                    onPressed: () async {
                      await app.account.signOut();
                      if (context.mounted) toast(context, 'Signed out. Your saved list stays on this phone.');
                    },
                  ),
                ),
              const SizedBox(height: 26),
              Center(child: Opacity(opacity: 0.7, child: SwLogo(height: 16))),
              const SizedBox(height: 8),
              Center(
                child: Text('Discover. Connect. Grow.  ·  Version $appVersion',
                    style: TextStyle(fontSize: 12.5, color: s.muted)),
              ),
            ]),
          );
        },
      );

  void _page(BuildContext context, Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  void _pickTheme(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: RadioGroup<String>(
            groupValue: app.settings.theme,
            onChanged: (v) {
              if (v != null) app.settings.setTheme(v);
              Navigator.pop(ctx);
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Appearance', style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 8),
              for (final (v, l) in const [('dark', 'Dark'), ('light', 'Light'), ('system', 'Same as phone')])
                RadioListTile<String>(value: v, title: Text(l)),
              const SizedBox(height: 12),
            ]),
          ),
        ),
      );

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
            'We delete your account, profile, tracker and notes within 30 days. Opportunities you submitted that were published may stay on the site without your name.\n\nThis opens an email to SWABUD from your email app. Send it from the address on your account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.sw.crimson, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Write the email'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await openEmail(context,
          subject: 'Account deletion request',
          body: 'Please delete my SWABUD account and all its data.\nAccount email: ${app.account.email}\n');
    }
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final acc = app.account;
    final p = acc.profile ?? const {};
    final sub = [p['programme'], p['college'], p['city']].where((x) => x is String && x.trim().isNotEmpty).join(' · ');
    final since = acc.memberSince;
    final applied = app.saved.items.values.where((x) => x.status == 'applied' || x.status == 'accepted').length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: lime.withValues(alpha: 0.3)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.alphaBlend(lime.withValues(alpha: s.dark ? 0.10 : 0.14), s.surface), s.surface],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Avatar(size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(acc.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(20, w: FontWeight.w700, color: s.ink)),
              const SizedBox(height: 2),
              Text(acc.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: s.muted)),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: s.ink2)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _Mini('${app.saved.items.length}', 'saved'),
          _Mini('$applied', 'applied'),
          _Mini(since == null ? '–' : fmtT(since.millisecondsSinceEpoch, year: true).split(' ').skip(1).join(' '), 'member since'),
        ]),
        if (app.saved.syncing) ...[
          const SizedBox(height: 12),
          Row(children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 8),
            Text('Syncing your saved list…', style: TextStyle(fontSize: 12.5, color: s.muted)),
          ]),
        ],
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  final String n, l;
  const _Mini(this.n, this.l);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n, style: display(19, color: context.sw.ink)),
          Text(l, style: TextStyle(fontSize: 12, color: context.sw.muted)),
        ]),
      );
}

class _GuestCard extends StatelessWidget {
  const _GuestCard();
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: s.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: s.surface2, shape: BoxShape.circle, border: Border.all(color: s.line)),
            child: Icon(Icons.person_outline_rounded, color: s.muted, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('You\'re browsing as a guest', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 3),
              Text('A free account unlocks everything.', style: TextStyle(fontSize: 13.5, color: s.muted)),
            ]),
          ),
        ]),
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

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _Group(this.title, this.rows);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 24, 0, 8),
        child: Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: s.muted)),
      ),
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.line)),
        child: Column(children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: s.line, indent: 56),
            r,
          ],
        ]),
      ),
    ]);
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String trailing;
  final bool danger, external;
  final VoidCallback onTap;
  const _Row(this.icon, this.title, {this.trailing = '', this.danger = false, this.external = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return ListTile(
      minTileHeight: 54,
      leading: Icon(icon, color: danger ? s.crimson : s.ink2),
      title: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: danger ? s.crimson : s.ink)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (trailing.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(trailing, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: s.muted)),
          ),
        const SizedBox(width: 4),
        Icon(external ? Icons.open_in_new_rounded : Icons.chevron_right_rounded, size: external ? 18 : 22, color: s.muted),
      ]),
      onTap: onTap,
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow(this.icon, this.title, this.sub, this.value, this.onChanged);
  @override
  Widget build(BuildContext context) => SwitchListTile(
        secondary: Icon(icon, color: context.sw.ink2),
        title: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: context.sw.ink)),
        subtitle: Text(sub, style: TextStyle(fontSize: 12.5, color: context.sw.muted)),
        value: value,
        onChanged: onChanged,
      );
}

/// A simple native text page.
class _TextPage extends StatelessWidget {
  final String title, lead;
  final List<(String, List<String>)> sections;
  const _TextPage({required this.title, required this.lead, required this.sections});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(22, 0, 22, 40), children: [
        Text(title, style: display(28, color: s.ink)),
        const SizedBox(height: 10),
        Text(lead, style: TextStyle(fontSize: 16.5, height: 1.55, color: s.ink)),
        for (final (h, ps) in sections) ...[
          Padding(padding: const EdgeInsets.only(top: 26, bottom: 8), child: Text(h, style: Theme.of(context).textTheme.titleLarge)),
          for (final p in ps)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: p.startsWith('• ')
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.check_rounded, size: 18, color: s.ok)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(p.substring(2), style: TextStyle(fontSize: 15.5, height: 1.55, color: s.ink2))),
                    ])
                  : Text(p, style: TextStyle(fontSize: 15.5, height: 1.55, color: s.ink2)),
            ),
        ],
      ]),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage(
        title: 'About SWABUD',
        lead: 'A free platform that lists checked opportunities for students in Nepal: hackathons, CTFs, internships, jobs, scholarships, events, courses, volunteering and student programmes.',
        sections: [
          ('What SWABUD does', [
            'Finds opportunities. We watch official platforms, college notices, community pages and organizer announcements.',
            'Checks them at the source. A post is only a lead. A listing goes live after we confirm the organizer, eligibility, dates, format, cost and the real application link on the official page.',
            'Keeps them up to date. Statuses and countdowns switch by themselves in Nepal time. We recheck open listings every week.',
            'Helps you apply. Members save opportunities, track each application from Saved to Accepted, keep notes, and get a heads-up before deadlines.',
          ]),
          ('Who it\'s for', [
            'Students in Nepal who are interested in technology, from first-year BCA, BIT, BSc CSIT and BE students to fresh graduates, in every province, not only Kathmandu valley.',
          ]),
          ('What we never do', [
            '• Charge students to see listings or to use their account',
            '• Sell or share student data',
            '• Promise jobs, visas or selection',
          ]),
          ('Does SWABUD run these opportunities?', [
            'No. Organizers run them. We check the details and send you to the official page to apply. SWABUD never asks you to pay to apply.',
          ]),
        ],
      );
}

class VerifyPolicyScreen extends StatelessWidget {
  const VerifyPolicyScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage(
        title: 'How we verify listings',
        lead: 'Trust is the reason SWABUD exists, so this is how every listing is checked, updated and corrected.',
        sections: [
          ('What counts as a source', [
            'Only the organizer\'s own website, verified social account or official email. Reposts, forwarded images and screenshots are treated as leads, never as sources. When an official site cannot be read, we say which other public listing we used and ask you to confirm on the official site.',
          ]),
          ('What we check', [
            '• Who runs it, and that the organizer is real',
            '• Who can apply, including age and country rules',
            '• Dates and deadlines, and the time zone',
            '• Format and location',
            '• Cost to students and any benefits',
            '• The real application link',
          ]),
          ('Dates and statuses', [
            'Every dated listing shows the day we last checked it. Statuses change to Closing soon seven days before a deadline and to Closed after it, automatically. We recheck open listings every week.',
          ]),
          ('What we reject', [
            'Anything that asks students to pay to reserve a place, has no verifiable organizer, asks for sensitive personal or financial details at the application stage, or promises guaranteed results.',
          ]),
          ('Corrections', [
            'Use Report a problem on any listing, or email info@swabud.tech. We check reports the same day where we can, fix the listing, and add a dated note describing the correction.',
          ]),
        ],
      );
}
