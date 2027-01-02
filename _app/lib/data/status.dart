/// Status engine: a Dart copy of phase() in _source/build.py and assets/js/main.js.
/// Every date is a day in Nepal time (UTC+5:45); deadlines end at 11:59 PM Nepal time.
library;

import 'models.dart';

const int kDay = 86400000;
const int kNptOffset = (5 * 60 + 45) * 60000;
const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

const statusLabels = {
  'open': 'Open',
  'closing': 'Closing soon',
  'live': 'Happening now',
  'upcoming': 'Upcoming',
  'rolling': 'Always open',
  'recurring': 'Opens yearly',
  'closed': 'Closed',
};
const statusRank = {'closing': 0, 'live': 1, 'open': 2, 'rolling': 3, 'upcoming': 4, 'recurring': 5, 'closed': 6};

/// Start of a YYYY-MM-DD day in Nepal, as UTC milliseconds.
int? sod(String s) {
  if (s.isEmpty) return null;
  final p = s.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime.utc(y, m, d).millisecondsSinceEpoch - kNptOffset;
}

int? eod(String s) {
  final t = sod(s);
  return t == null ? null : t + kDay - 1000;
}

class Phase {
  final String s; // status key
  final int? t; // the moment the countdown points at
  final String v; // Opens, Closes, Starts, Ends
  final String done; // Ended, Applications closed
  const Phase(this.s, this.t, this.v, this.done);
  String get label => statusLabels[s] ?? s;
  int get rank => statusRank[s] ?? 9;
  bool get isClosed => s == 'closed';
  bool get isOpenish => s == 'open' || s == 'closing' || s == 'rolling';
}

int nowMs() => DateTime.now().millisecondsSinceEpoch;

Phase phase(Opp d, [int? now]) {
  now ??= nowMs();
  var base = d.base;
  if (base == 'closed') return const Phase('closed', null, '', '');
  final op = sod(d.opens);
  if (op != null && now < op) return Phase('upcoming', op, 'Opens', '');
  if (op != null && base == 'upcoming') base = 'open';
  final dl = eod(d.deadline), st = sod(d.start), en = eod(d.end.isNotEmpty ? d.end : d.start);
  if (dl != null) {
    if (now > dl) {
      if (st != null && en != null && st <= now && now <= en) return Phase('live', en, 'Ends', '');
      return Phase('closed', null, '', en != null && now > en ? 'Ended' : 'Applications closed');
    }
    if (dl - now <= 7 * kDay) return Phase('closing', dl, 'Closes', '');
    return Phase(base == 'upcoming' ? 'upcoming' : 'open', dl, 'Closes', '');
  }
  if (st != null) {
    if (now < st) return Phase(base, st, 'Starts', '');
    if (en != null && now <= en) return Phase('live', en, 'Ends', '');
    return const Phase('closed', null, '', 'Ended');
  }
  return Phase(base, null, '', '');
}

String plural(int n, String w) => '$n $w${n == 1 ? '' : 's'}';

String spanText(int ms) {
  final days = ms ~/ kDay;
  if (days >= 1) return plural(days, 'day');
  if (ms >= 3600000) return plural(ms ~/ 3600000, 'hour');
  final m = ms ~/ 60000;
  return '${m < 1 ? 1 : m} min';
}

/// "Closes in 3 days", "Ended", ...
String countdownText(Phase ph, [int? now]) {
  if (ph.t == null) return ph.done;
  return '${ph.v} in ${spanText(ph.t! - (now ?? nowMs()))}';
}

DateTime _npt(int t) => DateTime.fromMillisecondsSinceEpoch(t + kNptOffset, isUtc: true);

/// 8 Jan 2027, in Nepal time.
String fmtT(int t, {bool year = true}) {
  final x = _npt(t);
  return '${x.day} ${months[x.month - 1]}${year ? ' ${x.year}' : ''}';
}

/// "2027-01-08" -> "8 Jan 2027"
String fmtIso(String iso, {bool year = true}) {
  final t = sod(iso);
  return t == null ? '' : fmtT(t, year: year);
}

String timeT(int t) {
  final x = _npt(t);
  final h = x.hour % 12 == 0 ? 12 : x.hour % 12;
  final m = x.minute.toString().padLeft(2, '0');
  return '$h:$m ${x.hour < 12 ? 'AM' : 'PM'}';
}

/// Day parts for date tiles: (day number, month)
(int, String) dayParts(int t) {
  final x = _npt(t);
  return (x.day, months[x.month - 1]);
}

/// Nepal-time date key, YYYY-MM-DD, for grouping by day.
String dayKey(int t) {
  final x = _npt(t);
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

/// The line under a card title: "Apply by 5 Jan 2027", "Starts 8 Jan", ...
String whenLine(Opp o) {
  if (o.deadline.isNotEmpty) return 'Apply by ${fmtIso(o.deadline)}';
  if (o.opens.isNotEmpty && (sod(o.opens) ?? 0) > nowMs()) return 'Opens ${fmtIso(o.opens)}';
  if (o.start.isNotEmpty) {
    final a = fmtIso(o.start), z = o.end.isNotEmpty && o.end != o.start ? fmtIso(o.end) : '';
    return z.isEmpty ? a : '$a to $z';
  }
  if (o.when.isNotEmpty) return o.when;
  return o.base == 'rolling' ? 'Apply any time' : (o.base == 'recurring' ? 'Opens every year' : '');
}

/// "In person · Kathmandu valley"
String whereLine(Opp o) {
  final bits = <String>[];
  if (o.mode.isNotEmpty) bits.add(o.mode);
  if (o.placeLabel.isNotEmpty) {
    bits.add(o.placeLabel);
  } else if (o.location.isNotEmpty && o.modeKey != 'online') {
    bits.add(o.location);
  }
  return bits.join(' · ');
}

/// Order used by lists: most urgent status first, then the nearest date.
int compareOpps(Opp a, Opp b, int now) {
  final pa = phase(a, now), pb = phase(b, now);
  final r = pa.rank.compareTo(pb.rank);
  if (r != 0) return r;
  final ta = pa.t, tb = pb.t;
  if (ta != null && tb != null && ta != tb) return ta.compareTo(tb);
  if (ta != null && tb == null) return -1;
  if (ta == null && tb != null) return 1;
  return a.title.toLowerCase().compareTo(b.title.toLowerCase());
}
