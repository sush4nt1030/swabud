import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/status.dart';
import 'me.dart' show placeLabel;
import 'theme.dart';
import 'widgets.dart';

/// First launch: what SWABUD is, what you're into, and where you can join from.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pc = PageController();
  int _page = 0;
  final _picked = <String>{};
  String _place = '';
  bool _remind = true;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    tapFeedback();
    if (_page < 2) {
      await _pc.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
      return;
    }
    if (_remind && !kIsWeb) await app.reminders.requestPermission();
    app.settings.finishOnboarding(interests: [..._picked], place: _place, reminders: _remind);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
            child: Row(children: [
              for (var i = 0; i < 3; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.only(right: 6),
                  width: i == _page ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _page ? (s.dark ? lime : navy) : s.lineStrong,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => app.settings.finishOnboarding(interests: const [], place: '', reminders: true),
                child: const Text('Skip'),
              ),
            ]),
          ),
          Expanded(
            child: PageView(
              controller: _pc,
              onPageChanged: (p) => setState(() => _page = p),
              children: [
                _Welcome(f),
                _Interests(f, _picked, () => setState(() {})),
                _Place(f, _place, _remind, (p) => setState(() => _place = p), (r) => setState(() => _remind = r)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _next,
                child: Text(switch (_page) {
                  0 => 'Get started',
                  1 => _picked.isEmpty ? 'Show me everything' : 'Continue',
                  _ => 'Start exploring',
                }),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final Feed? f;
  const _Welcome(this.f);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final open = f?.listings.where((o) => phase(o).isOpenish).length ?? 0;
    const fan = ['hackathons', 'scholarships', 'internships'];
    final counts = <String, int>{};
    for (final o in f?.listings ?? const <Opp>[]) {
      if (phase(o).isOpenish) counts[o.category] = (counts[o.category] ?? 0) + 1;
    }
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight - 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              height: 240,
              child: Stack(clipBehavior: Clip.none, children: [
                for (final (i, id) in fan.indexed)
                  Positioned(
                    left: 8.0 + i * 34,
                    top: 6.0 + i * 56,
                    child: Transform.rotate(
                      angle: (-0.06 + i * 0.05),
                      child: Container(
                        width: 250,
                        height: 112,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        decoration: BoxDecoration(
                          color: s.pass(id),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 8))],
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(catIconFor(id), color: Colors.white, size: 22),
                            const SizedBox(width: 10),
                            Text(f?.cat(id).short ?? id, style: display(19, w: FontWeight.w700, color: Colors.white)),
                            const Spacer(),
                            Text('${counts[id] ?? 0} open', style: txt(13.5, FontWeight.w800, Colors.white.withValues(alpha: 0.8), 1.2)),
                          ]),
                          const Spacer(),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.7), size: 22),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 28),
            Text('Every real opportunity for students in Nepal.', style: display(34, color: s.ink, height: 1.08)),
            const SizedBox(height: 14),
            Text(
              '${open > 0 ? '$open open right now. ' : ''}Hackathons, internships, jobs, scholarships and events, each checked at the official source.',
              style: txt(16.5, FontWeight.w500, s.muted, 1.5),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Interests extends StatelessWidget {
  final Feed? f;
  final Set<String> picked;
  final VoidCallback changed;
  const _Interests(this.f, this.picked, this.changed);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final cats = f?.categories ?? const <Category>[];
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), children: [
      Text('What are you looking for?', style: display(30, color: s.ink, height: 1.1)),
      const SizedBox(height: 8),
      Text('Pick as many as you like. Home shows these first.', style: txt(16, FontWeight.w500, s.muted, 1.45)),
      const SizedBox(height: 20),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.92,
        children: [
          for (final c in cats)
            _PickTile(
              on: picked.contains(c.id),
              color: s.pass(c.id),
              icon: catIcon(c.icon),
              label: c.short,
              onTap: () {
                tapFeedback();
                picked.contains(c.id) ? picked.remove(c.id) : picked.add(c.id);
                changed();
              },
            ),
        ],
      ),
    ]);
  }
}

class _PickTile extends StatelessWidget {
  final bool on;
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PickTile({required this.on, required this.color, required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: on ? color : s.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: on ? Colors.white.withValues(alpha: 0.35) : Colors.transparent, width: 2),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 28, color: on ? Colors.white : color),
                const Spacer(),
                Text(label, maxLines: 2, style: txt(14, FontWeight.w800, on ? Colors.white : s.ink, 1.15)),
              ]),
            ),
            if (on)
              const Positioned(top: 10, right: 10, child: Icon(Icons.check_circle_rounded, size: 20, color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  final Feed? f;
  final String place;
  final bool remind;
  final ValueChanged<String> onPlace;
  final ValueChanged<bool> onRemind;
  const _Place(this.f, this.place, this.remind, this.onPlace, this.onRemind);
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final opts = ['', 'valley', 'outside', for (final p in f?.provinces ?? const <Province>[]) p.id];
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), children: [
      Text('Where can you join from?', style: display(30, color: s.ink, height: 1.1)),
      const SizedBox(height: 8),
      Text('For in-person events. Online ones always show.', style: txt(16, FontWeight.w500, s.muted, 1.45)),
      const SizedBox(height: 18),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in opts)
          ChoiceChip(
            showCheckmark: false,
            label: Text(placeLabel(f, k)),
            selected: place == k,
            onSelected: (_) {
              tapFeedback();
              onPlace(k);
            },
          ),
      ]),
      const SizedBox(height: 26),
      Group(margin: EdgeInsets.zero, [
        GroupTile(
          Icons.notifications_active_rounded,
          'Remind me before deadlines',
          subtitle: '3 days and 1 day before a saved opportunity closes',
          trailing: Switch(value: remind, onChanged: onRemind),
          onTap: () => onRemind(!remind),
        ),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Icon(Icons.lock_rounded, size: 16, color: s.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text('These choices stay on your phone. You can change them any time in Me.',
              style: txt(13.5, FontWeight.w500, s.muted, 1.4)),
        ),
      ]),
    ]);
  }
}
