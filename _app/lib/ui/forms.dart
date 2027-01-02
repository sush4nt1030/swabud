/// Forms that stay inside the app: report a listing, contact, suggest an opportunity, delete account.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/inbox.dart';
import '../data/models.dart';
import 'nav.dart';
import 'theme.dart';
import 'widgets.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

Widget _label(BuildContext context, String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(t, style: txt(14, FontWeight.w700, context.sw.ink2, 1.2)),
    );

Widget _choices(BuildContext context, List<String> opts, String value, ValueChanged<String> pick) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in opts)
          ChoiceChip(
            showCheckmark: false,
            label: Text(o),
            selected: value == o,
            onSelected: (_) => pick(o),
          ),
      ],
    );

/// Shown when the message service can't be reached: explains, and offers the email app as a last resort.
class _SendError extends StatelessWidget {
  final String reason;
  final String subject, body;
  const _SendError(this.reason, this.subject, this.body);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: s.crimson.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(Icons.error_outline_rounded, color: s.crimson, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text('$reason Try again in a moment.', style: txt(14, FontWeight.w600, s.ink, 1.35))),
        TextButton(
          onPressed: () async {
            final ok = await emailFallback(subject: subject, body: body);
            if (!ok && context.mounted) toast(context, 'Write to $inboxEmail');
          },
          child: const Text('Use email'),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- report a listing

Future<void> showReportSheet(BuildContext context, Opp o) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ReportSheet(o),
    );

class _ReportSheet extends StatefulWidget {
  final Opp o;
  const _ReportSheet(this.o);
  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  static const _problems = ['Dates or deadline changed', 'Link doesn\'t work', 'Looks fake or unsafe', 'Something else'];
  String _problem = _problems.first;
  final _details = TextEditingController();
  late final _email = TextEditingController(text: app.account.email);
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    _email.dispose();
    super.dispose();
  }

  String get _body => 'Listing: ${widget.o.title}\nLink: ${widget.o.webUrl}\nProblem: $_problem\n\n${_details.text.trim()}';

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isNotEmpty && !_emailRe.hasMatch(email)) {
      setState(() => _error = 'Check the email address.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final err = await sendToInbox({
      'listing': widget.o.title,
      'slug': widget.o.slug,
      'link': widget.o.webUrl,
      'problem': _problem,
      'details': _details.text.trim(),
      'email': email,
      if (app.account.signedIn) 'name': app.account.name,
    }, 'SWABUD report: ${widget.o.title}', page: 'opportunities/${widget.o.slug}.html');
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
      toast(context, 'Report sent. Thank you, we\'ll check it.');
    } else {
      setState(() {
        _sending = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Report a problem', style: display(23, w: FontWeight.w700, color: s.ink)),
          const SizedBox(height: 4),
          Text(widget.o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(14.5, FontWeight.w500, s.muted)),
          _label(context, 'What\'s wrong?'),
          _choices(context, _problems, _problem, (v) => setState(() => _problem = v)),
          _label(context, 'Details'),
          TextField(
            controller: _details,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'What did you see? Paste the correct date or link if you have it.'),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Your email, if you want a reply'),
          ),
          if (_error != null) _SendError(_error!, 'Report: ${widget.o.title}', _body),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _sending ? null : _send,
              child: _sending
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: navy))
                  : const Text('Send report'),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- contact

class ContactScreen extends StatefulWidget {
  final String topic, message;
  const ContactScreen({super.key, this.topic = 'A question', this.message = ''});
  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  static const _topics = ['A question', 'Is this real?', 'Report a listing', 'Partner with SWABUD', 'Something else'];
  late String _topic = _topics.contains(widget.topic) ? widget.topic : _topics.first;
  late final _name = TextEditingController(text: app.account.signedIn ? app.account.name : '');
  late final _email = TextEditingController(text: app.account.email);
  late final _msg = TextEditingController(text: widget.message);
  bool _sending = false, _sent = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_name.text.trim().isEmpty || !_emailRe.hasMatch(_email.text.trim()) || _msg.text.trim().length < 5) {
      setState(() => _error = 'Add your name, a working email and a message.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final err = await sendToInbox({
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'topic': _topic,
      'message': _msg.text.trim(),
    }, 'SWABUD contact: $_topic', page: 'contact.html');
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = err == null;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Scaffold(
      appBar: AppBar(title: const Text('Contact us')),
      body: _sent
          ? Center(
              child: EmptyState(
                icon: Icons.mark_email_read_rounded,
                title: 'Message sent',
                text: 'We\'ll reply to ${_email.text.trim()}.',
                button: 'Done',
                onButton: () => Navigator.pop(context),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
              Text('Write to the SWABUD team. Your message goes straight to our inbox.',
                  style: txt(15.5, FontWeight.w500, s.ink2, 1.5)),
              _label(context, 'Topic'),
              _choices(context, _topics, _topic, (v) => setState(() => _topic = v)),
              const SizedBox(height: 18),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Your name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Your email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _msg,
                minLines: 5,
                maxLines: 10,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
              ),
              if (_error != null)
                _SendError(_error!, 'SWABUD contact: $_topic', _msg.text.trim()),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: navy))
                    : const Text('Send message'),
              ),
              const SizedBox(height: 22),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Or write to $inboxEmail', style: txt(14, FontWeight.w600, s.muted)),
                IconButton(
                  tooltip: 'Copy email address',
                  icon: Icon(Icons.copy_rounded, size: 18, color: s.muted),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: inboxEmail));
                    toast(context, 'Email address copied');
                  },
                ),
              ]),
            ]),
    );
  }
}

// ---------------------------------------------------------------- suggest an opportunity

class SuggestScreen extends StatefulWidget {
  const SuggestScreen({super.key});
  @override
  State<SuggestScreen> createState() => _SuggestScreenState();
}

class _SuggestScreenState extends State<SuggestScreen> {
  static const _formats = ['Online', 'In person', 'Online or in person'];
  static const _relations = ['I am a student sharing it', 'I am the organizer', 'I am part of the organizing team'];
  final _title = TextEditingController(), _org = TextEditingController(), _link = TextEditingController();
  final _loc = TextEditingController(), _who = TextEditingController(), _desc = TextEditingController();
  String _cat = '', _format = '', _relation = _relations.first;
  DateTime? _deadline;
  bool _sending = false, _sent = false;
  String? _error;
  Future<List<Map<String, dynamic>>>? _mine;

  @override
  void initState() {
    super.initState();
    _mine = app.account.mySubmissions();
  }

  @override
  void dispose() {
    for (final c in [_title, _org, _link, _loc, _who, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final link = _link.text.trim();
    if (_title.text.trim().isEmpty || _org.text.trim().isEmpty || _cat.isEmpty) {
      setState(() => _error = 'Add the title, the organizer and a category.');
      return;
    }
    if (!RegExp(r'^https?://\S+\.\S+').hasMatch(link)) {
      setState(() => _error = 'Add the official link, starting with https://');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    String? iso(DateTime? d) => d == null
        ? null
        : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final err = await app.account.submitOpportunity({
      'title': _title.text.trim(),
      'category': _cat,
      'organizer': _org.text.trim(),
      'official_link': link,
      if (_deadline != null) 'deadline': iso(_deadline),
      if (_format.isNotEmpty) 'format': _format,
      if (_loc.text.trim().isNotEmpty) 'location': _loc.text.trim(),
      if (_who.text.trim().isNotEmpty) 'who_can_apply': _who.text.trim(),
      if (_desc.text.trim().isNotEmpty) 'description': _desc.text.trim(),
      'relationship': _relation,
      'contact_name': app.account.name,
      'contact_email': app.account.email,
    });
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = err == null;
      _error = err;
      if (_sent) _mine = app.account.mySubmissions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed;
    if (!app.account.signedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Suggest an opportunity')),
        body: Center(
          child: EmptyState(
            icon: Icons.add_task_rounded,
            title: 'Sign in to suggest one',
            text: 'Members can send opportunities for the SWABUD team to check at the source.',
            button: 'Sign in',
            onButton: () async {
              final ok = await openSignIn(context);
              if (ok == true && context.mounted) setState(() {});
            },
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Suggest an opportunity')),
      body: _sent
          ? ListView(children: [
              EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'Sent for checking',
                text: 'We check every suggestion on the organizer\'s own page before it goes live.',
                button: 'Suggest another',
                onButton: () => setState(() {
                  _sent = false;
                  for (final c in [_title, _org, _link, _loc, _who, _desc]) {
                    c.clear();
                  }
                  _cat = '';
                  _format = '';
                  _deadline = null;
                }),
              ),
              _Mine(_mine),
            ])
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
              Text('Found something students should know about? Send it in and we\'ll check it at the source.',
                  style: txt(15.5, FontWeight.w500, s.ink2, 1.5)),
              const SizedBox(height: 18),
              TextField(controller: _title, maxLength: 140, decoration: const InputDecoration(labelText: 'Title')),
              _label(context, 'Category'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in f?.categories ?? const <Category>[])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(c.short),
                    selected: _cat == c.label,
                    onSelected: (_) => setState(() => _cat = c.label),
                  ),
              ]),
              const SizedBox(height: 18),
              TextField(controller: _org, maxLength: 120, decoration: const InputDecoration(labelText: 'Organizer')),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Official link', hintText: 'https://'),
              ),
              _label(context, 'Deadline'),
              OutlinedButton.icon(
                icon: const Icon(Icons.event_rounded, size: 20),
                label: Text(_deadline == null
                    ? 'Pick a date (optional)'
                    : '${_deadline!.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][_deadline!.month - 1]} ${_deadline!.year}'),
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                      context: context, firstDate: now, lastDate: DateTime(now.year + 2), initialDate: _deadline ?? now);
                  if (d != null) setState(() => _deadline = d);
                },
              ),
              _label(context, 'Format'),
              _choices(context, _formats, _format, (v) => setState(() => _format = v)),
              const SizedBox(height: 18),
              TextField(controller: _loc, maxLength: 100, decoration: const InputDecoration(labelText: 'Location (optional)')),
              TextField(controller: _who, maxLength: 200, decoration: const InputDecoration(labelText: 'Who can apply (optional)')),
              TextField(
                controller: _desc,
                minLines: 3,
                maxLines: 8,
                maxLength: 1500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Short description (optional)', alignLabelWithHint: true),
              ),
              _label(context, 'You are'),
              _choices(context, _relations, _relation, (v) => setState(() => _relation = v)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(_error!, style: txt(14, FontWeight.w700, s.crimson, 1.35)),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: navy))
                    : const Text('Send for checking'),
              ),
              _Mine(_mine),
            ]),
    );
  }
}

class _Mine extends StatelessWidget {
  final Future<List<Map<String, dynamic>>>? mine;
  const _Mine(this.mine);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: mine,
        builder: (context, snap) {
          final items = snap.data ?? const [];
          if (items.isEmpty) return const SizedBox.shrink();
          final s = context.sw;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionHead('Your suggestions', padding: EdgeInsets.fromLTRB(4, 28, 4, 10)),
            Group(margin: EdgeInsets.zero, indent: 16, [
              for (final x in items)
                GroupTile(
                  Icons.description_outlined,
                  '${x['title'] ?? ''}',
                  subtitle: '${x['category'] ?? ''}',
                  trailing: Tag(
                    switch (x['status']) { 'published' => 'Live', 'declined' => 'Not listed', _ => 'Checking' },
                    switch (x['status']) { 'published' => s.ok, 'declined' => s.muted, _ => s.info },
                  ),
                ),
            ]),
          ]);
        },
      );
}

// ---------------------------------------------------------------- account deletion

Future<void> requestDeletion(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete your account?'),
      content: const Text(
          'We delete your account, profile, tracker and notes within 30 days. Opportunities you submitted that were published may stay on the site without your name.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: ctx.sw.crimson, foregroundColor: Colors.white, minimumSize: const Size(0, 46)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Send request'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final acc = app.account;
  final err = await sendToInbox({
    'name': acc.name,
    'email': acc.email,
    'account_id': acc.user?.id ?? '',
    'request': 'Please delete my SWABUD account and its data.',
  }, 'SWABUD: Account deletion request - ${acc.email}', page: 'profile.html');
  if (!context.mounted) return;
  if (err == null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request sent'),
        content: Text('We\'ll delete your account within 30 days and confirm by email to ${acc.email}.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  } else {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Couldn\'t send the request'),
        content: Text('$err Try again later, or send it by email from ${acc.email}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Close')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use email')),
        ],
      ),
    );
    if (retry == true) {
      await emailFallback(
          subject: 'Account deletion request', body: 'Please delete my SWABUD account and all its data.\nAccount email: ${acc.email}\n');
    }
  }
}
