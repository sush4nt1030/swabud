import 'dart:convert';

import 'package:flutter/services.dart' show Clipboard, rootBundle;
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/nepali_date.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

class _Tool {
  final String id, title, sub;
  final IconData icon;
  final bool members;
  const _Tool(this.id, this.icon, this.title, this.sub, {this.members = false});
}

const _tools = [
  _Tool('check', Icons.shield_outlined, 'Is it real?', 'Check an offer, link or message for scam signs'),
  _Tool('calendar', Icons.calendar_month_outlined, 'Deadline calendar', 'Every deadline and event by day', members: true),
  _Tool('map', Icons.map_outlined, 'Nepal opportunity map', 'What\'s open in every province'),
  _Tool('ended', Icons.history_rounded, 'Ended opportunities', 'Past listings, kept for reference'),
];

Future<void> openTool(BuildContext context, String id) => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => switch (id) {
          'check' => const CheckScreen(),
          'calendar' => const CalendarScreen(),
          'map' => const MapScreen(),
          _ => const EndedScreen(),
        },
      ),
    );

/// Two-by-two grid of tool tiles (Tools tab and Home).
class ToolGrid extends StatelessWidget {
  const ToolGrid({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.18,
      children: [
        for (final t in _tools)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => openTool(context, t.id),
              child: Ink(
                decoration: cardBox(context),
                padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: s.accent.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(12)),
                      child: Icon(t.icon, color: s.accent, size: 22),
                    ),
                    const Spacer(),
                    if (t.members && !app.account.signedIn) Icon(Icons.lock_outline_rounded, size: 17, color: s.muted),
                  ]),
                  const Spacer(),
                  Text(t.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: s.ink, height: 1.2)),
                  const SizedBox(height: 3),
                  Text(t.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: s.muted, height: 1.3)),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.account,
        builder: (context, _) {
          final s = context.sw;
          return SafeArea(
            bottom: false,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 32), children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Row(children: [
                  Expanded(child: Text('Tools', style: display(28, color: s.ink))),
                  const AccountAction(),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 18),
                child: Text('Free tools to plan applications and stay safe from fake offers.', style: Theme.of(context).textTheme.bodyMedium),
              ),
              const ToolGrid(),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: cardBox(context),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.campaign_outlined, color: s.accent),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Know an opportunity we missed?', style: Theme.of(context).textTheme.titleMedium)),
                  ]),
                  const SizedBox(height: 8),
                  Text('Send us the official link. We check it at the source before it goes up. Listing is free for organizers and students.',
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Suggest an opportunity'),
                    onPressed: () => openEmail(context,
                        subject: 'Opportunity suggestion',
                        body: 'Title:\nOrganizer:\nOfficial link:\nDeadline:\nWho can apply:\n'),
                  ),
                ]),
              ),
            ]),
          );
        },
      );
}

// ───────────────────────── Is it real? ─────────────────────────

class _Link {
  final String host, path;
  const _Link(this.host, this.path);
}

class _Res {
  final String level; // ok, info, warn, bad, unknown
  final String text;
  final String? slug;
  const _Res(this.level, this.text, [this.slug]);
}

const _sld = ['com', 'edu', 'org', 'gov', 'net', 'ac', 'co', 'mil'];

_Link? _hostOf(String u) {
  final m = RegExp(r'^(?:[a-z][a-z0-9+.-]*:\/\/)?(?:[^@\/\s]+@)?([a-z0-9.-]+\.[a-z]{2,})(?::\d+)?(\/[^\s]*)?').firstMatch(u.toLowerCase());
  if (m == null) return null;
  return _Link(m.group(1)!.replaceFirst(RegExp(r'^www\.'), '').replaceFirst(RegExp(r'\.$'), ''),
      (m.group(2) ?? '/').replaceFirst(RegExp(r'''[).,;'"]+$'''), ''));
}

String _base(String host) {
  final p = host.split('.');
  if (p.length >= 3 && p.last.length == 2 && _sld.contains(p[p.length - 2])) return p.sublist(p.length - 3).join('.');
  return p.sublist(p.length < 2 ? 0 : p.length - 2).join('.');
}

List<_Link> _findLinks(String text) {
  final seen = <String>{}, res = <_Link>[];
  final re = RegExp(r'''\b(?:https?:\/\/)?(?:[a-z0-9-]+\.)+[a-z]{2,}(?:\/[^\s<>"']*)?''', caseSensitive: false);
  final tld = RegExp(r'\.(com|org|net|edu|gov|np|ae|uk|jp|au|ca|de|io|in|info|me|ly|gl|gg|co|ac|dev|tech|site|online|xyz)(\/|$)', caseSensitive: false);
  for (final m in re.allMatches(text)) {
    final raw = m.group(0)!;
    if (m.start > 0 && text[m.start - 1] == '@') continue;
    if (!RegExp(r'^https?:\/\/', caseSensitive: false).hasMatch(raw) && !tld.hasMatch(raw)) continue;
    final h = _hostOf(raw);
    if (h != null && seen.add(h.host + h.path)) res.add(h);
  }
  return res;
}

_Res _checkLink(_Link l, Map<String, dynamic> c) {
  final generic = [for (final x in (c['generic'] as List? ?? const [])) '$x'];
  final short = [for (final x in (c['short'] as List? ?? const [])) '$x'];
  final official = [for (final x in (c['official'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
  final brands = [for (final x in (c['brands'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
  final gen = generic.contains(l.host) || generic.contains(_base(l.host));
  if (short.contains(l.host)) {
    return _Res('warn', '${l.host} is a link shortener, so you can\'t see where it really goes. Ask for the full official link, or find the opportunity on the organizer\'s own site.');
  }
  Map<String, dynamic>? hit;
  for (final o in official) {
    final oh = '${o['h']}', op = '${o['p']}';
    if (gen) {
      if (l.host == oh && op != '/' && '${l.path}/'.startsWith('${op.replaceFirst(RegExp(r'/$'), '')}/')) hit = o;
    } else if (l.host == oh || l.host.endsWith('.$oh') || (_base(l.host) == _base(oh) && !generic.contains(_base(oh)))) {
      hit = o;
    }
    if (hit != null) break;
  }
  if (hit != null) {
    final u = '${hit['u'] ?? ''}';
    final slug = u.startsWith('opportunities/') ? u.substring(14).replaceFirst('.html', '') : null;
    return _Res('ok', '${l.host} matches the official site of ${hit['t']}, which SWABUD has checked.', slug);
  }
  if (gen) {
    return _Res('info', '${l.host} is a platform where anyone can make a page or form. It may be genuine, but check that the organizer links to it from their own website or verified account.');
  }
  final lab = _base(l.host).split('.').first;
  for (final b in brands) {
    final bl = '${b['l']}', bb = '${b['b']}';
    if (lab != bl && l.host.contains(bl) && _base(l.host) != bb) {
      return _Res('bad', '${l.host} uses the name "$bl" but it is not the official site. The real one is $bb. Look-alike addresses are a common trick.');
    }
  }
  if (l.host.endsWith('.ae')) {
    return _Res('warn', '${l.host} is a UAE address. In 2025 Nepali students lost lakhs to fake institutes in UAE free zones. Check the institute with the Ministry of Education (moest.gov.np) before you pay anything.');
  }
  return _Res('unknown', '${l.host} is not one of the official sites SWABUD has checked. That doesn\'t make it fake, but confirm it yourself.');
}

final _signs = <(String, String, RegExp, String)>[
  ('bad', 'Asks you to pay to apply, confirm or reserve a seat',
      RegExp(r'\b(processing|registration|application|confirmation|reservation|booking|service|admission|visa) (fee|fees|charge|charges)\b|\bpay (rs\.?|npr|usd|\$|inr)|\bdeposit\b|\b(seat|slot) (booking|reservation|confirm)|\bconfirm (your|ur) (seat|selection|admission)|शुल्क|पैसा (तिर्|बुझा)|paisa (tirnu|tirnus|bujhau)', caseSensitive: false),
      'Real scholarships and fellowships don\'t charge you to receive them. A fee to "confirm" a prize or seat is the most common scam.'),
  ('bad', 'Promises a guaranteed visa, job, admission or scholarship',
      RegExp(r'\bguarantee(d|s)?\b|\b100 ?% (visa|job|placement|scholarship|admission|success)|\bsure ?shot\b|पक्का|pakka (visa|job)', caseSensitive: false),
      'Nobody honest can guarantee a visa or a selection. Embassies and universities decide that.'),
  ('bad', 'Asks for ID documents, bank details or passwords',
      RegExp(r'\b(citizenship|nagarikta)\b|नागरिकता|\bpassport (copy|number|scan)|\bbank (account|details|statement|login)|\botp\b|\bpassword\b|\bpin (code|number)\b|\bcvv\b', caseSensitive: false),
      'Never send your citizenship, passport, bank details or any code by chat. Official programmes collect documents through their own secure portal.'),
  ('bad', 'Says you won something you never applied for',
      RegExp(r'\byou (have )?(won|been selected|been awarded|been shortlisted)\b|\bcongratulations?\b.*\b(selected|winner|won|awarded)\b|\blucky (winner|draw)\b', caseSensitive: false, dotAll: false),
      'If you didn\'t apply, you can\'t have been selected.'),
  ('warn', 'Pushes you to hurry',
      RegExp(r'\b(only|last) (\d+ )?(seats?|slots?|hours?|days?) (left|remaining)\b|\btoday only\b|\bact (now|fast)\b|\blimited seats?\b|\bimmediately\b|\burgent(ly)?\b|\bwithin 24 hours\b|\bdeadline today\b', caseSensitive: false),
      'Pressure to decide fast is how scammers stop you from checking.'),
  ('warn', 'Contact is only a personal phone, WhatsApp or free email',
      RegExp(r'\b(whatsapp|viber|telegram|imo)\b|@(gmail|yahoo|hotmail|outlook|proton(mail)?)\.(com|me)|\b9[78]\d{8}\b', caseSensitive: false),
      'Real organizations use their own email domain and website. A Gmail address or a WhatsApp number alone is not enough.'),
  ('warn', 'Mentions a study-abroad agent or consultancy',
      RegExp(r'\bconsult(ancy|ancies|ant|ants)\b|\b(agent|agency)\b|\bvisa process(ing)?\b|\bfile (open|opening|processing)\b', caseSensitive: false),
      'Check that the consultancy holds a valid licence from the Ministry of Education, and never pay an agent for a scholarship. Scholarships like Chevening, Fulbright, MEXT or Gates Cambridge are applied for directly, for free.'),
  ('warn', 'Mentions a UAE free-zone institute',
      RegExp(r'\b(ajman|sharjah|dubai|ras al ?khaimah|rak|fujairah|umm al ?quwain)\b[\s\S]{0,80}\b(free ?zone|university|college|institute|campus)\b|\bfree ?zone\b[\s\S]{0,40}\b(university|college|institute)\b', caseSensitive: false),
      'In 2025 many Nepali students paid up to Rs 15 lakh to fake institutes in UAE free zones. The Ministry of Education started listing them. Check before paying.'),
];

class CheckScreen extends StatefulWidget {
  const CheckScreen({super.key});
  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  final _t = TextEditingController();
  List<_Res>? _links;
  List<(String, String, RegExp, String)> _found = const [];
  bool _hadLinks = false;

  static const _examples = [
    ('A fake scholarship fee message',
        'Congratulations! You have been selected for the Chevening Scholarship 2027. Pay the processing fee of Rs 25,000 within 24 hours to confirm your seat. Contact our agent on WhatsApp 9812345678. Visit chevening-scholarship-nepal.com'),
    ('A UAE free-zone college offer',
        'Study in Dubai! Admission open at an Ajman free zone university. 100% visa guarantee, only 5 seats left. Our consultancy processes your file in 7 days.'),
    ('A real official link', 'https://www.chevening.org/scholarships/'),
  ];

  void _run() {
    final text = _t.text.trim();
    if (text.length < 4) return;
    FocusScope.of(context).unfocus();
    final c = app.data.feed?.check ?? const {};
    final links = _findLinks(text);
    setState(() {
      _hadLinks = links.isNotEmpty;
      _links = [for (final l in links.take(8)) _checkLink(l, c)];
      _found = _signs.where((x) => x.$3.hasMatch(text)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Scaffold(
      appBar: AppBar(title: const Text('Is it real?')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        Text('Paste a link, a message, a poster\'s text or an offer letter. We compare it with the official sites SWABUD has checked and look for the warning signs seen in scams in Nepal.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.lock_outline_rounded, size: 15, color: s.muted),
          const SizedBox(width: 6),
          Expanded(child: Text('Checked on your phone. Nothing is sent anywhere.', style: TextStyle(fontSize: 12.5, color: s.muted))),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _t,
          minLines: 5,
          maxLines: 10,
          maxLength: 4000,
          decoration: const InputDecoration(hintText: 'Paste it here', counterText: ''),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: FilledButton.icon(icon: const Icon(Icons.shield_outlined, size: 19), label: const Text('Check it'), onPressed: _run),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: () async {
              final d = await Clipboard.getData('text/plain');
              if (d?.text != null) {
                _t.text = d!.text!;
                _run();
              }
            },
            child: const Text('Paste'),
          ),
        ]),
        const SizedBox(height: 14),
        Text('Or try an example:', style: TextStyle(fontSize: 13, color: s.muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in _examples)
            ActionChip(
              label: Text(e.$1),
              onPressed: () {
                _t.text = e.$2;
                _run();
              },
            ),
        ]),
        if (_links != null) ..._result(context),
      ]),
    );
  }

  List<Widget> _result(BuildContext context) {
    final s = context.sw;
    final links = _links!;
    final bad = _found.any((x) => x.$1 == 'bad') || links.any((r) => r.level == 'bad');
    final warn = _found.isNotEmpty || links.any((r) => r.level == 'warn');
    final ok = links.isNotEmpty && links.every((r) => r.level == 'ok');
    final (level, icon, title, text) = bad
        ? ('bad', Icons.gpp_bad_outlined, 'Warning signs found', 'This has signs we see in scams. Don\'t pay anything or send documents until you have confirmed it on the organizer\'s official website.')
        : ok && !warn
            ? ('ok', Icons.verified_user_outlined, 'The link matches a verified official site', 'Good sign. Still open the link yourself and make sure the dates and details match the message.')
            : warn
                ? ('warn', Icons.report_gmailerrorred_rounded, 'Be careful', 'We found things worth checking before you go further.')
                : ('unknown', Icons.shield_outlined, 'We couldn\'t confirm this', 'Nothing obviously wrong, but it isn\'t something SWABUD has verified. Find it on the organizer\'s own website before you apply.');
    Color col(String l) => switch (l) { 'ok' => s.ok, 'bad' => s.crimson, 'warn' => const Color(0xFFF5B942), 'info' => s.info, _ => s.muted };
    Widget item(String l, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: s.line)),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(width: 4, color: col(l)),
                Expanded(child: Padding(padding: const EdgeInsets.all(12), child: child)),
              ]),
            ),
          ),
        );
    return [
      const SizedBox(height: 26),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: col(level).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: col(level).withValues(alpha: 0.45)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 30, color: col(level)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: display(18, w: FontWeight.w700, color: s.ink, height: 1.25)),
              const SizedBox(height: 6),
              Text(text, style: TextStyle(fontSize: 14.5, height: 1.5, color: s.ink2)),
            ]),
          ),
        ]),
      ),
      if (links.isNotEmpty) ...[
        Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text('Links', style: Theme.of(context).textTheme.titleMedium)),
        for (final r in links)
          item(
            r.level,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.text, style: TextStyle(fontSize: 14, height: 1.5, color: s.ink2)),
              if (r.slug != null && app.data.feed?.bySlug[r.slug] != null)
                TextButton(onPressed: () => openSlug(r.slug!), child: const Text('Open the SWABUD listing')),
            ]),
          ),
      ],
      if (_found.isNotEmpty) ...[
        Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text('Warning signs in the text', style: Theme.of(context).textTheme.titleMedium)),
        for (final f in _found)
          item(
            f.$1,
            Text.rich(TextSpan(children: [
              TextSpan(text: '${f.$2}. ', style: TextStyle(fontWeight: FontWeight.w700, color: s.ink)),
              TextSpan(text: f.$4),
            ]), style: TextStyle(fontSize: 14, height: 1.5, color: s.ink2)),
          ),
      ],
      if (!_hadLinks)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text('Tip: paste the link too, if there is one. Links are the easiest thing to check.', style: TextStyle(fontSize: 13.5, color: s.muted)),
        ),
      Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text('What to do next', style: Theme.of(context).textTheme.titleMedium)),
      for (final t in const [
        'Search for the opportunity on SWABUD, or on the organizer\'s official website, and compare the details.',
        'Never pay to receive a scholarship, prize or selection, and never send passwords, OTP codes or ID copies by chat.',
        'Not sure? Send it to SWABUD and we will look into it. You can also report fraud to the Nepal Police Cyber Bureau.',
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_outline_rounded, size: 19, color: s.ok)),
            const SizedBox(width: 10),
            Expanded(child: Text(t, style: TextStyle(fontSize: 14.5, height: 1.5, color: s.ink2))),
          ]),
        ),
      OutlinedButton.icon(
        icon: const Icon(Icons.mail_outline_rounded, size: 18),
        label: const Text('Send it to SWABUD'),
        onPressed: () => openEmail(context, subject: 'Is this real?', body: 'I got this and I\'m not sure it\'s real:\n\n${_t.text.trim()}\n'),
      ),
    ];
  }
}

// ───────────────────────── Deadline calendar ─────────────────────────

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month;
  String? _day;
  bool _mine = false;

  @override
  void initState() {
    super.initState();
    final n = DateTime.fromMillisecondsSinceEpoch(nowMs() + kNptOffset, isUtc: true);
    _month = DateTime.utc(n.year, n.month);
    _day = dayKey(nowMs());
  }

  /// day key -> list of (listing, what happens that day)
  Map<String, List<(Opp, String)>> _events(Feed f) {
    final m = <String, List<(Opp, String)>>{};
    void add(String iso, Opp o, String what) {
      if (iso.isEmpty || sod(iso) == null) return;
      (m[iso] ??= []).add((o, what));
    }

    for (final o in f.listings) {
      if (_mine && !app.saved.isSaved(o.slug)) continue;
      add(o.deadline, o, 'Deadline');
      add(o.opens, o, 'Opens');
      if (o.start.isNotEmpty) add(o.start, o, o.end.isNotEmpty && o.end != o.start ? 'Starts' : 'Happens');
      if (o.end.isNotEmpty && o.end != o.start) add(o.end, o, 'Ends');
    }
    return m;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.account, app.saved, app.data]),
        builder: (context, _) {
          final s = context.sw;
          final f = app.data.feed!;
          if (!app.account.signedIn) {
            return Scaffold(
              appBar: AppBar(title: const Text('Deadline calendar')),
              body: Center(
                child: EmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Sign in to see the calendar',
                  text: 'Every deadline, opening and event by day, with Nepali dates. Free for SWABUD members.',
                  button: 'Sign in',
                  onButton: () => openSignIn(context),
                ),
              ),
            );
          }
          final ev = _events(f);
          final first = _month;
          final days = DateTime.utc(first.year, first.month + 1, 0).day;
          final lead = first.weekday % 7; // Sunday first, as in Nepal
          final today = dayKey(nowMs());
          String key(int d) => '${first.year}-${first.month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
          final sel = _day != null ? (ev[_day] ?? const []) : const <(Opp, String)>[];
          final bs1 = toBsParts(first.year, first.month, 1), bs2 = toBsParts(first.year, first.month, days);
          final bsLabel = bs1 == null || bs2 == null
              ? ''
              : bs1.m == bs2.m
                  ? '${bsMonthsNe[bs1.m]} ${nd(bs1.y)}'
                  : '${bsMonthsNe[bs1.m]} – ${bsMonthsNe[bs2.m]} ${nd(bs2.y)}';
          return Scaffold(
            appBar: AppBar(title: const Text('Deadline calendar')),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              Row(children: [
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() => _month = DateTime.utc(_month.year, _month.month - 1)),
                ),
                Expanded(
                  child: Column(children: [
                    Text('${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][first.month - 1]} ${first.year}',
                        style: display(19, w: FontWeight.w700, color: s.ink)),
                    if (bsLabel.isNotEmpty) Text(bsLabel, style: TextStyle(fontSize: 13, color: s.muted)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(() => _month = DateTime.utc(_month.year, _month.month + 1)),
                ),
              ]),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('All listings')),
                  ButtonSegment(value: true, label: Text('My saved')),
                ],
                selected: {_mine},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _mine = v.first),
              ),
              const SizedBox(height: 14),
              Row(children: [
                for (final w in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                  Expanded(child: Center(child: Text(w, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: s.muted)))),
              ]),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.82,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (var d = 1; d <= days; d++)
                    Builder(builder: (context) {
                      final k = key(d);
                      final items = ev[k] ?? const [];
                      final isSel = _day == k, isToday = today == k;
                      final hasDl = items.any((x) => x.$2 == 'Deadline');
                      final bs = toBsParts(first.year, first.month, d);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _day = k),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: isSel ? lime : (isToday ? s.surface : null),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isToday && !isSel ? s.accent : Colors.transparent),
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('$d',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: isSel ? navy : s.ink, fontFeatures: tabular)),
                            if (bs != null)
                              Text(nd(bs.d), style: TextStyle(fontSize: 10, color: isSel ? navy.withValues(alpha: 0.7) : s.muted)),
                            const SizedBox(height: 3),
                            SizedBox(
                              height: 6,
                              child: items.isEmpty
                                  ? null
                                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(shape: BoxShape.circle, color: isSel ? navy : (hasDl ? s.crimson : s.info)),
                                      ),
                                      if (items.length > 1) ...[
                                        const SizedBox(width: 2),
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(shape: BoxShape.circle, color: isSel ? navy : s.accent),
                                        ),
                                      ],
                                    ]),
                            ),
                          ]),
                        ),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 10),
              Row(children: [
                _Legend(s.crimson, 'Deadline'),
                const SizedBox(width: 16),
                _Legend(s.info, 'Opens or event'),
              ]),
              const SizedBox(height: 20),
              if (_day != null) ...[
                Text(_dayTitle(_day!), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                if (sel.isEmpty)
                  Text(_mine ? 'Nothing you saved happens on this day.' : 'Nothing on this day.', style: Theme.of(context).textTheme.bodyMedium)
                else
                  for (final (o, what) in sel)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => openOpp(context, o),
                          child: Ink(
                            decoration: cardBox(context, cat: o.category, radius: 16),
                            padding: const EdgeInsets.all(12),
                            child: Row(children: [
                              CatBadge(o.category, size: 36),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(what,
                                      style: TextStyle(
                                          fontSize: 12.5, fontWeight: FontWeight.w800, color: what == 'Deadline' ? s.crimson : s.info)),
                                  Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: s.ink)),
                                ]),
                              ),
                              Icon(Icons.chevron_right_rounded, color: s.muted),
                            ]),
                          ),
                        ),
                      ),
                    ),
              ],
            ]),
          );
        },
      );

  String _dayTitle(String k) {
    final t = sod(k)!;
    final w = const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][DateTime.parse(k).weekday - 1];
    final bs = bsText(k);
    return '$w ${fmtT(t, year: false)}${bs.isEmpty ? '' : '  ·  $bs'}';
  }
}

class _Legend extends StatelessWidget {
  final Color c;
  final String t;
  const _Legend(this.c, this.t);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(t, style: TextStyle(fontSize: 12.5, color: context.sw.muted)),
      ]);
}

// ───────────────────────── Nepal map ─────────────────────────

class _Shapes {
  final double w, h;
  final Map<String, Path> paths;
  const _Shapes(this.w, this.h, this.paths);
}

Future<_Shapes>? _shapes;

Future<_Shapes> _loadShapes() async {
  final j = jsonDecode(await rootBundle.loadString('assets/data/nepal-provinces.json')) as Map<String, dynamic>;
  final out = <String, Path>{};
  final cmd = RegExp(r'([MLZ])([^MLZ]*)');
  (j['provinces'] as Map).forEach((id, v) {
    final p = Path();
    for (final m in cmd.allMatches('${(v as Map)['d']}')) {
      final nums = m.group(2)!.split(RegExp(r'[ ,]+')).where((x) => x.isNotEmpty).map(double.parse).toList();
      switch (m.group(1)) {
        case 'M':
          p.moveTo(nums[0], nums[1]);
        case 'L':
          for (var i = 0; i + 1 < nums.length; i += 2) {
            p.lineTo(nums[i], nums[i + 1]);
          }
        case 'Z':
          p.close();
      }
    }
    out['$id'] = p;
  });
  return _Shapes((j['w'] as num).toDouble(), (j['h'] as num).toDouble(), out);
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  String? _sel;

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed!;
    final now = nowMs();
    final live = f.listings.where((o) => !phase(o, now).isClosed).toList();
    final counts = {for (final p in f.provinces) p.id: live.where((o) => o.place.contains(p.id)).length};
    final anywhere = live.where((o) => o.place.contains('anywhere')).length;
    final maxN = counts.values.fold<int>(1, (a, b) => a > b ? a : b);
    final sel = _sel == null ? null : f.provinces.firstWhere((p) => p.id == _sel);
    final selItems = sel == null ? const <Opp>[] : (live.where((o) => o.place.contains(sel.id)).toList()..sort((a, b) => compareOpps(a, b, now)));
    return Scaffold(
      appBar: AppBar(title: const Text('Nepal opportunity map')),
      body: FutureBuilder<_Shapes>(
        future: _shapes ??= _loadShapes(),
        builder: (context, snap) {
          final sh = snap.data;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            Text('Tap a province to see what students there can join in person. $anywhere more are online or open across Nepal.',
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            AspectRatio(
              aspectRatio: 1000 / 572,
              child: sh == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(builder: (context, box) {
                      final scale = box.maxWidth / sh.w;
                      return GestureDetector(
                        onTapUp: (d) {
                          final pt = d.localPosition / scale;
                          for (final e in sh.paths.entries) {
                            if (e.value.contains(pt)) {
                              setState(() => _sel = _sel == e.key ? null : e.key);
                              return;
                            }
                          }
                        },
                        child: CustomPaint(
                          size: Size(box.maxWidth, box.maxHeight),
                          painter: _MapPainter(sh, scale, counts, maxN, _sel, s),
                        ),
                      );
                    }),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in f.provinces)
                ChoiceChip(
                  showCheckmark: false,
                  selected: _sel == p.id,
                  side: BorderSide(color: _sel == p.id ? s.accent : s.lineStrong),
                  label: Text('${p.name}  ${counts[p.id]}'),
                  onSelected: (_) => setState(() => _sel = _sel == p.id ? null : p.id),
                ),
            ]),
            const SizedBox(height: 18),
            if (sel != null) ...[
              Row(children: [
                Expanded(child: Text('${sel.name} Province', style: Theme.of(context).textTheme.titleLarge)),
                TextButton(onPressed: () => openExplore(place: sel.id), child: const Text('Open in Explore')),
              ]),
              const SizedBox(height: 8),
              if (selItems.isEmpty)
                Text('Nothing in person here right now. Online opportunities are open to you too.', style: Theme.of(context).textTheme.bodyMedium)
              else
                for (final o in selItems) OppCard(o, compact: true),
            ],
          ]);
        },
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final _Shapes sh;
  final double scale;
  final Map<String, int> counts;
  final int maxN;
  final String? sel;
  final Sw s;
  _MapPainter(this.sh, this.scale, this.counts, this.maxN, this.sel, this.s);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 / scale
      ..color = s.bg;
    final centers = <String, Offset>{};
    sh.paths.forEach((id, p) {
      final n = counts[id] ?? 0;
      final a = 0.12 + 0.6 * (n / maxN);
      final base = s.dark ? lime : const Color(0xFF3E6B00);
      final fill = Paint()..color = id == sel ? lime : Color.alphaBlend(base.withValues(alpha: a), s.surface);
      canvas.drawPath(p, fill);
      canvas.drawPath(p, stroke);
      centers[id] = p.getBounds().center;
    });
    canvas.restore();
    for (final e in centers.entries) {
      final n = counts[e.key] ?? 0;
      final tp = TextPainter(
        text: TextSpan(
          text: '$n',
          style: TextStyle(fontFamily: 'Sora', fontWeight: FontWeight.w800, fontSize: 15, color: e.key == sel ? navy : s.ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final c = e.value * scale;
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.sel != sel || old.s != s || old.scale != scale || old.counts != counts;
}

// ───────────────────────── Ended ─────────────────────────

class EndedScreen extends StatelessWidget {
  const EndedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final f = app.data.feed!;
    final now = nowMs();
    int last(Opp o) => [sod(o.end), sod(o.start), sod(o.deadline)].whereType<int>().fold(0, (a, b) => a > b ? a : b);
    final ended = f.listings.where((o) => phase(o, now).isClosed).toList()..sort((a, b) => last(b).compareTo(last(a)));
    return Scaffold(
      appBar: AppBar(title: const Text('Ended opportunities')),
      body: ended.isEmpty
          ? const EmptyState(icon: Icons.history_rounded, title: 'Nothing has ended yet', text: 'Listings move here after their dates pass.')
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: ended.length + 1,
              itemBuilder: (context, i) => i == 0
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                      child: Text('${ended.length} listings whose dates have passed, kept for reference. Many run every year, so save one to plan for next time.',
                          style: Theme.of(context).textTheme.bodyMedium),
                    )
                  : OppCard(ended[i - 1], compact: true),
            ),
    );
  }
}
