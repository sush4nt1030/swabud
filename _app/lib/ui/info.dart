/// Text pages shown natively: About, and the site's policy pages from the app feed.
library;

import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import 'nav.dart';
import 'theme.dart';

/// Opens privacy, terms or editorial-policy as an app screen (from the feed).
void openPage(BuildContext context, String key, String fallbackTitle) {
  final p = app.data.feed?.pages[key];
  if (p == null) {
    openLink(context, 'https://www.swabud.tech/$key.html', title: fallbackTitle);
    return;
  }
  push(context, TextPage(title: p.title, lead: p.lead, sections: p.sections));
}

class TextPage extends StatelessWidget {
  final String title, lead;
  final List<PageSection> sections;
  const TextPage({super.key, required this.title, required this.lead, required this.sections});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar.large(
          title: Text(title, style: display(26, color: s.ink)),
          backgroundColor: s.bg,
          surfaceTintColor: Colors.transparent,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 48),
          sliver: SliverList.list(children: [
            if (lead.isNotEmpty) Text(lead, style: txt(16.5, FontWeight.w500, s.ink, 1.55)),
            for (final sec in sections) ...[
              Padding(
                padding: const EdgeInsets.only(top: 28, bottom: 10),
                child: Text(sec.heading, style: display(19, w: FontWeight.w700, color: s.ink)),
              ),
              for (final b in sec.blocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: b.item
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Padding(
                              padding: const EdgeInsets.only(top: 3), child: Icon(Icons.check_rounded, size: 18, color: s.ok)),
                          const SizedBox(width: 10),
                          Expanded(child: Text(b.text, style: txt(15.5, FontWeight.w400, s.ink2, 1.55))),
                        ])
                      : Text(b.text, style: txt(15.5, FontWeight.w400, s.ink2, 1.6)),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

PageSection _sec(String h, List<String> ps) =>
    PageSection(h, [for (final p in ps) p.startsWith('• ') ? PageBlock(true, p.substring(2)) : PageBlock(false, p)]);

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => TextPage(
        title: 'About SWABUD',
        lead:
            'A free platform that lists checked opportunities for students in Nepal: hackathons, CTFs, internships, jobs, scholarships, events, courses, volunteering and student programmes.',
        sections: [
          _sec('What SWABUD does', [
            'Finds opportunities. We watch official platforms, college notices, community pages and organizer announcements.',
            'Checks them at the source. A post is only a lead. A listing goes live after we confirm the organizer, eligibility, dates, format, cost and the real application link on the official page.',
            'Keeps them up to date. Statuses and countdowns switch by themselves in Nepal time. We recheck open listings every week.',
            'Helps you apply. Members save opportunities, track each application from Saved to Accepted, keep notes, and get a reminder before deadlines.',
          ]),
          _sec('Who it\'s for', [
            'Students in Nepal who are interested in technology, from first-year BCA, BIT, BSc CSIT and BE students to fresh graduates, in every province, not only Kathmandu valley.',
          ]),
          _sec('What we never do', [
            '• Charge students to see listings or to use their account',
            '• Sell or share student data',
            '• Promise jobs, visas or selection',
          ]),
          _sec('Does SWABUD run these opportunities?', [
            'No. Organizers run them. We check the details and send you to the official page to apply. SWABUD never asks you to pay to apply.',
          ]),
        ],
      );
}
