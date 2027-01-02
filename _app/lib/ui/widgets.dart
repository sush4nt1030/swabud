/// Building blocks shared by every screen.
library;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';

IconData catIcon(String icon) => switch (icon) {
      'trophy' => Icons.emoji_events_outlined,
      'shield' => Icons.shield_outlined,
      'briefcase' => Icons.work_outline_rounded,
      'idcard' => Icons.badge_outlined,
      'globe' => Icons.public_rounded,
      'mic' => Icons.mic_none_rounded,
      'book' => Icons.menu_book_outlined,
      'heart' => Icons.volunteer_activism_outlined,
      'users' => Icons.groups_outlined,
      _ => Icons.grid_view_rounded,
    };

class SwLogo extends StatelessWidget {
  final double height;
  final bool onDark;
  const SwLogo({super.key, this.height = 20, this.onDark = false});
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        onDark || context.sw.dark ? 'assets/img/logo-wordmark-white.svg' : 'assets/img/logo-wordmark.svg',
        height: height,
        semanticsLabel: 'SWABUD',
      );
}

class CatBadge extends StatelessWidget {
  final String cat;
  final double size;
  const CatBadge(this.cat, {super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final c = context.sw.cat(cat);
    final f = app.data.feed;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.sw.dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: c.withValues(alpha: 0.28)),
      ),
      child: Icon(catIcon(f?.cat(cat).icon ?? ''), size: size * 0.55, color: c),
    );
  }
}

class StatusPill extends StatelessWidget {
  final Phase ph;
  final bool small;
  const StatusPill(this.ph, {super.key, this.small = false});
  @override
  Widget build(BuildContext context) {
    final c = context.sw.status(ph.s);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 3 : 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(ph.label, style: TextStyle(fontSize: small ? 12 : 12.5, fontWeight: FontWeight.w700, color: c, height: 1.2)),
      ]),
    );
  }
}

class SaveButton extends StatelessWidget {
  final Opp o;
  final double size;
  const SaveButton(this.o, {super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.saved,
        builder: (context, _) {
          final on = app.saved.isSaved(o.slug);
          return IconButton(
            tooltip: on ? 'Remove from saved' : 'Save',
            visualDensity: VisualDensity.compact,
            onPressed: () => toggleSave(context, o),
            icon: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                size: size, color: on ? context.sw.accent : context.sw.muted),
          );
        },
      );
}

Widget _metaRow(BuildContext context, IconData i, String t, {int lines = 1}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(i, size: 15, color: context.sw.muted)),
        const SizedBox(width: 7),
        Expanded(
            child: Text(t,
                maxLines: lines,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: context.sw.ink2, height: 1.35))),
      ]),
    );

BoxDecoration cardBox(BuildContext context, {String? cat, double radius = 20}) {
  final s = context.sw;
  final c = cat == null ? null : s.cat(cat);
  return BoxDecoration(
    color: s.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: s.line),
    gradient: c == null
        ? null
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.alphaBlend(c.withValues(alpha: s.dark ? 0.07 : 0.045), s.surface), s.surface],
            stops: const [0, 0.55],
          ),
  );
}

/// The main listing card used in lists.
class OppCard extends StatelessWidget {
  final Opp o;
  final bool compact;
  const OppCard(this.o, {super.key, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed!;
    return ValueListenableBuilder<int>(
      valueListenable: app.data.clock,
      builder: (context, now, _) {
        final ph = phase(o, now);
        final cd = countdownText(ph, now);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => openOpp(context, o),
              child: Ink(
                decoration: cardBox(context, cat: o.category),
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CatBadge(o.category, size: 28),
                    const SizedBox(width: 8),
                    Text(f.cat(o.category).short,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: s.cat(o.category))),
                    if (o.pay.isNotEmpty) ...[
                      Text('  ·  ', style: TextStyle(color: s.muted, fontSize: 13)),
                      Text(o.pay, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s.ink2)),
                    ],
                    const Spacer(),
                    SaveButton(o),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(right: 10, top: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.title, style: display(17, w: FontWeight.w700, color: s.ink, height: 1.25)),
                      const SizedBox(height: 3),
                      Text(o.organizer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, color: s.muted)),
                      if (whenLine(o).isNotEmpty) _metaRow(context, Icons.event_outlined, whenLine(o)),
                      if (!compact && whereLine(o).isNotEmpty) _metaRow(context, Icons.place_outlined, whereLine(o)),
                      const SizedBox(height: 12),
                      Row(children: [
                        StatusPill(ph, small: true),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(cd,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: ph.s == 'closing' ? s.crimson : s.ink2,
                                  fontFeatures: tabular)),
                        ),
                        if (o.free)
                          Text('Free', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: s.ok)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A narrower card for sideways-scrolling rails.
class RailCard extends StatelessWidget {
  final Opp o;
  const RailCard(this.o, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final f = app.data.feed!;
    return ValueListenableBuilder<int>(
      valueListenable: app.data.clock,
      builder: (context, now, _) {
        final ph = phase(o, now);
        return SizedBox(
          width: 268,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => openOpp(context, o),
              child: Ink(
                decoration: cardBox(context, cat: o.category),
                padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CatBadge(o.category, size: 26),
                    const SizedBox(width: 8),
                    Text(f.cat(o.category).short,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: s.cat(o.category))),
                  ]),
                  const SizedBox(height: 10),
                  Text(o.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: display(15.5, w: FontWeight.w700, color: s.ink, height: 1.28)),
                  const SizedBox(height: 4),
                  Text(o.organizer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: s.muted)),
                  const Spacer(),
                  if (o.placeLabel.isNotEmpty || o.modeKey == 'online')
                    Row(children: [
                      Icon(Icons.place_outlined, size: 14, color: s.muted),
                      const SizedBox(width: 5),
                      Expanded(
                          child: Text(o.placeLabel.isNotEmpty ? o.placeLabel : 'Online',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: s.ink2))),
                    ]),
                  const SizedBox(height: 10),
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
            ),
          ),
        );
      },
    );
  }
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHead(this.title, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 12, 10),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final String? button;
  final VoidCallback? onButton;
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.button, this.onButton});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: s.surface, shape: BoxShape.circle, border: Border.all(color: s.line)),
          child: Icon(icon, size: 30, color: s.accent),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        if (button != null) ...[
          const SizedBox(height: 18),
          FilledButton(onPressed: onButton, child: Text(button!)),
        ],
      ]),
    );
  }
}

class Avatar extends StatelessWidget {
  final double size;
  const Avatar({super.key, this.size = 36});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.account,
        builder: (context, _) => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: lime, shape: BoxShape.circle),
          child: Text(app.account.initials,
              style: TextStyle(fontFamily: 'Sora', fontWeight: FontWeight.w800, fontSize: size * 0.36, color: navy)),
        ),
      );
}

/// Top-right of the main screens: the avatar for members, a Sign in pill for visitors.
class AccountAction extends StatelessWidget {
  const AccountAction({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.account,
        builder: (context, _) => app.account.signedIn
            ? Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(customBorder: const CircleBorder(), onTap: () => goTab(4), child: const Avatar(size: 34)),
              )
            : Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 16)),
                  onPressed: () => openSignIn(context),
                  child: const Text('Sign in'),
                ),
              ),
      );
}

/// Shown at the top of lists while the phone is offline.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.data,
        builder: (context, _) {
          if (!app.data.offline) return const SizedBox.shrink();
          final s = context.sw;
          final t = app.data.updatedAt;
          return Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: s.line)),
            child: Row(children: [
              Icon(Icons.cloud_off_rounded, size: 18, color: s.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t == null
                      ? 'You\'re offline. Showing the listings saved in the app.'
                      : 'You\'re offline. Showing listings from ${fmtT(t.millisecondsSinceEpoch)}.',
                  style: TextStyle(fontSize: 13, color: s.ink2),
                ),
              ),
              TextButton(onPressed: app.data.refresh, child: const Text('Retry')),
            ]),
          );
        },
      );
}

void toast(BuildContext context, String msg, {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      duration: const Duration(seconds: 3),
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}
