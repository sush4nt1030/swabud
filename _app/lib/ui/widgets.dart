/// Building blocks shared by every screen: passes, list rows, grouped lists.
library;

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/nepali_date.dart';
import '../data/status.dart';
import 'nav.dart';
import 'theme.dart';

IconData catIcon(String icon) => switch (icon) {
      'trophy' => Icons.emoji_events_rounded,
      'shield' => Icons.shield_rounded,
      'briefcase' => Icons.work_rounded,
      'idcard' => Icons.badge_rounded,
      'globe' => Icons.school_rounded,
      'mic' => Icons.mic_rounded,
      'book' => Icons.menu_book_rounded,
      'heart' => Icons.volunteer_activism_rounded,
      'users' => Icons.groups_rounded,
      _ => Icons.grid_view_rounded,
    };

IconData catIconFor(String cat) => catIcon(app.data.feed?.cat(cat).icon ?? '');

void tapFeedback() => HapticFeedback.lightImpact();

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

/// A category as a filled, app-icon-like tile.
class CatTile extends StatelessWidget {
  final String cat;
  final double size;
  const CatTile(this.cat, {super.key, this.size = 46});
  @override
  Widget build(BuildContext context) {
    final c = context.sw.pass(cat);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(c, Colors.white, 0.12)!, c],
        ),
      ),
      child: Icon(catIconFor(cat), size: size * 0.5, color: Colors.white),
    );
  }
}

/// "● Closes in 3 days", coloured by status.
class StatusLine extends StatelessWidget {
  final Phase ph;
  final int now;
  final double size;
  const StatusLine(this.ph, this.now, {super.key, this.size = 13.5});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final c = s.status(ph.s);
    final text = ph.t == null ? (ph.isClosed ? (ph.done.isEmpty ? 'Closed' : ph.done) : ph.label) : countdownText(ph, now);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 7),
      Flexible(
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: txt(size, FontWeight.w700, ph.s == 'closing' ? s.crimson : s.ink2, 1.2)
                .copyWith(fontFeatures: tabular)),
      ),
    ]);
  }
}

class SaveButton extends StatelessWidget {
  final Opp o;
  final double size;
  final Color? color;
  const SaveButton(this.o, {super.key, this.size = 24, this.color});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.saved,
        builder: (context, _) {
          final on = app.saved.isSaved(o.slug);
          return IconButton(
            tooltip: on ? 'Remove from saved' : 'Save',
            onPressed: () => toggleSave(context, o),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
                  key: ValueKey(on), size: size, color: color ?? (on ? context.sw.accent : context.sw.muted)),
            ),
          );
        },
      );
}

/// One opportunity as a native list row.
class OppRow extends StatelessWidget {
  final Opp o;
  final bool save;
  const OppRow(this.o, {super.key, this.save = true});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return ValueListenableBuilder<int>(
      valueListenable: app.data.clock,
      builder: (context, now, _) {
        final ph = phase(o, now);
        final where = o.placeLabel.isNotEmpty ? o.placeLabel : (o.modeKey == 'online' ? 'Online' : o.location);
        return InkWell(
          onTap: () => openOpp(context, o),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 14, save ? 6 : 20, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CatTile(o.category),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(16, FontWeight.w700, s.ink, 1.28)),
                  const SizedBox(height: 3),
                  Text([o.organizer, if (where.isNotEmpty) where].join('  ·  '),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(13.5, FontWeight.w500, s.muted, 1.3)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Flexible(child: StatusLine(ph, now, size: 13)),
                    if (o.pay == 'Paid') ...[const SizedBox(width: 8), Tag('Paid', s.ok)],
                    if (o.free && o.pay != 'Paid') ...[const SizedBox(width: 8), Tag('Free', s.info)],
                  ]),
                ]),
              ),
              if (save) SaveButton(o, size: 23),
            ]),
          ),
        );
      },
    );
  }
}

class Tag extends StatelessWidget {
  final String t;
  final Color c;
  const Tag(this.t, this.c, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: txt(11.5, FontWeight.w800, c, 1.3)),
      );
}

/// Rows with inset dividers between them.
class RowList extends StatelessWidget {
  final List<Opp> items;
  const RowList(this.items, {super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(indent: 80, endIndent: 20),
          OppRow(items[i]),
        ],
      ]);
}

/// The big number on a pass: (number, unit, caption).
(String, String, String) passCount(Phase ph, int now) {
  if (ph.t == null) return ('', '', ph.isClosed ? (ph.done.isEmpty ? 'Closed' : ph.done) : ph.label);
  final ms = ph.t! - now;
  final cap = switch (ph.v) {
    'Closes' => 'left to apply',
    'Opens' => 'until it opens',
    'Starts' => 'until it starts',
    'Ends' => 'until it ends',
    _ => '',
  };
  if (ms >= kDay) {
    final d = ms ~/ kDay;
    return ('$d', d == 1 ? 'day' : 'days', cap);
  }
  if (ms >= 3600000) {
    final h = ms ~/ 3600000;
    return ('$h', h == 1 ? 'hour' : 'hours', cap);
  }
  final m = (ms ~/ 60000).clamp(1, 59);
  return ('$m', 'min', cap);
}

/// The date on a pass's stub, in A.D. and B.S.
(String, String) passDate(Opp o, Phase ph) {
  final iso = switch (ph.v) {
    'Closes' => o.deadline,
    'Opens' => o.opens,
    'Starts' => o.start,
    'Ends' => o.end.isNotEmpty ? o.end : o.start,
    _ => '',
  };
  if (iso.isEmpty) return (whenLine(o), '');
  return ('${ph.v} ${fmtIso(iso, year: false)}', bsText(iso));
}

/// An opportunity as a ticket: category colour on top, the countdown on a torn-off stub.
class PassCard extends StatelessWidget {
  final Opp o;
  final double stub;
  const PassCard(this.o, {super.key, this.stub = 80});

  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    final c = s.pass(o.category);
    final f = app.data.feed!;
    return ValueListenableBuilder<int>(
      valueListenable: app.data.clock,
      builder: (context, now, _) {
        final ph = phase(o, now);
        final (n, unit, cap) = passCount(ph, now);
        final (dateAd, dateBs) = passDate(o, ph);
        return GestureDetector(
          onTap: () => openOpp(context, o),
          child: LayoutBuilder(builder: (context, box) {
            final cut = box.maxHeight - stub;
            return ClipPath(
              clipper: TicketClipper(cut),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color.lerp(c, Colors.white, 0.08)!, Color.lerp(c, Colors.black, 0.4)!],
                  ),
                ),
                child: Stack(children: [
                  Positioned(
                    right: -26,
                    top: -18,
                    child: Icon(catIconFor(o.category), size: 160, color: Colors.white.withValues(alpha: 0.09)),
                  ),
                  Positioned.fill(child: CustomPaint(painter: PerforationPainter(cut))),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: cut,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                            decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(catIconFor(o.category), size: 15, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(f.cat(o.category).short, style: txt(12.5, FontWeight.w800, Colors.white, 1.2)),
                            ]),
                          ),
                          const Spacer(),
                          if (ph.s == 'closing' || ph.s == 'live')
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                              child: Text(ph.label, style: txt(12, FontWeight.w800, c, 1.2)),
                            ),
                        ]),
                        const Spacer(),
                        Text(o.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: display(21, w: FontWeight.w700, color: Colors.white, height: 1.15)),
                        const SizedBox(height: 6),
                        Text(o.organizer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: txt(13.5, FontWeight.w600, Colors.white.withValues(alpha: 0.78), 1.2)),
                      ]),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: stub,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 10, 20, 12),
                      child: Row(children: [
                        if (n.isNotEmpty) ...[
                          Text(n, style: display(40, color: Colors.white, height: 1).copyWith(fontFeatures: tabular)),
                          const SizedBox(width: 8),
                          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(unit, style: txt(15, FontWeight.w800, Colors.white, 1.1)),
                            Text(cap, style: txt(12, FontWeight.w600, Colors.white.withValues(alpha: 0.75), 1.2)),
                          ]),
                        ] else
                          Text(cap, style: txt(15, FontWeight.w800, Colors.white, 1.2)),
                        const Spacer(),
                        Flexible(
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(dateAd,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: txt(13.5, FontWeight.w800, Colors.white, 1.2)),
                            if (dateBs.isNotEmpty)
                              Text(dateBs, style: txt(12.5, FontWeight.w600, Colors.white.withValues(alpha: 0.75), 1.3)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
            );
          }),
        );
      },
    );
  }
}

class TicketClipper extends CustomClipper<Path> {
  final double cut;
  final double radius;
  const TicketClipper(this.cut, {this.radius = 26});
  @override
  Path getClip(Size size) {
    const notch = 12.0;
    final rect = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, cut), radius: notch))
      ..addOval(Rect.fromCircle(center: Offset(size.width, cut), radius: notch));
    return Path.combine(PathOperation.difference, rect, holes);
  }

  @override
  bool shouldReclip(TicketClipper old) => old.cut != cut;
}

class PerforationPainter extends CustomPainter {
  final double cut;
  final Color color;
  const PerforationPainter(this.cut, {this.color = const Color(0x59FFFFFF)});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (double x = 20; x < size.width - 20; x += 10) {
      canvas.drawLine(Offset(x, cut), Offset(x + 4, cut), p);
    }
  }

  @override
  bool shouldRepaint(PerforationPainter old) => old.cut != cut || old.color != color;
}

/// A rounded group of rows, like a settings list.
class Group extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets margin;
  final double indent;
  const Group(this.children, {super.key, this.margin = const EdgeInsets.symmetric(horizontal: 16), this.indent = 56});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(20)),
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: indent, color: s.line),
            children[i],
          ],
        ]),
      ),
    );
  }
}

class GroupTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle, value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor, titleColor;
  final bool external;
  const GroupTile(this.icon, this.title,
      {super.key,
      this.subtitle,
      this.value,
      this.trailing,
      this.onTap,
      this.iconColor,
      this.titleColor,
      this.external = false});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(children: [
            Icon(icon, size: 22, color: iconColor ?? s.ink2),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: txt(15.5, FontWeight.w600, titleColor ?? s.ink, 1.3)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: txt(13.5, FontWeight.w500, s.muted, 1.35)),
                ],
              ]),
            ),
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: txt(14, FontWeight.w600, s.muted, 1.2)),
                ),
              ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(external ? Icons.north_east_rounded : Icons.chevron_right_rounded, size: 22, color: s.muted),
              ),
          ]),
        ),
      ),
    );
  }
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  const SectionHead(this.title,
      {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(20, 28, 10, 8)});
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Text(title, style: display(20, w: FontWeight.w700, color: context.sw.ink))),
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
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 44),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(24)),
          child: Icon(icon, size: 34, color: s.accent),
        ),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: display(21, w: FontWeight.w700, color: s.ink)),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: txt(15, FontWeight.w500, s.muted, 1.5)),
        if (button != null) ...[
          const SizedBox(height: 20),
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
          child: app.account.signedIn
              ? Text(app.account.initials, style: display(size * 0.38, color: navy, height: 1))
              : Icon(Icons.person_rounded, size: size * 0.58, color: navy),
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
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(Icons.cloud_off_rounded, size: 19, color: s.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t == null
                      ? 'Offline. Showing the listings saved in the app.'
                      : 'Offline. Showing listings from ${fmtT(t.millisecondsSinceEpoch)}.',
                  style: txt(13.5, FontWeight.w600, s.ink2, 1.3),
                ),
              ),
              TextButton(onPressed: app.data.refresh, child: const Text('Retry')),
            ]),
          );
        },
      );
}

/// Pill-shaped switcher for 2 to 4 short options.
class Segmented extends StatelessWidget {
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChanged;
  const Segmented({super.key, required this.labels, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final s = context.sw;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(99)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (i != value) {
                  tapFeedback();
                  onChanged(i);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: i == value ? (s.dark ? lime : navy) : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: txt(14, i == value ? FontWeight.w800 : FontWeight.w600,
                        i == value ? (s.dark ? navy : Colors.white) : s.ink2, 1.2)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Blurred bar behind content that scrolls under it.
class FrostBar extends StatelessWidget {
  final Widget child;
  const FrostBar({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: ColoredBox(color: context.sw.bg.withValues(alpha: 0.86), child: child),
        ),
      );
}

void toast(BuildContext context, String msg, {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      duration: Duration(seconds: action == null ? 3 : 5),
      persist: false, // messages with a button (View, Undo) still go away by themselves
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}
