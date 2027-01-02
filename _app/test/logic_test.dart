import 'package:flutter_test/flutter_test.dart';
import 'package:swabud/data/models.dart';
import 'package:swabud/data/nepali_date.dart';
import 'package:swabud/data/status.dart';

Opp opp({String deadline = '', String start = '', String end = '', String opens = '', String base = 'open'}) => Opp.fromJson({
      'slug': 'x', 'title': 'X', 'category': 'jobs', 'organizer': 'Org', 'deadline': deadline, 'start': start, 'end': end,
      'opens': opens, 'base': base,
    });

int npt(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h).millisecondsSinceEpoch - kNptOffset;

void main() {
  group('Nepali dates', () {
    test('first day of the table', () => expect(bsText('2025-04-14'), 'बैशाख १, २०८२'));
    test('a deadline in Poush 2083', () => expect(bsText('2027-01-05'), 'पुस २१, २०८३'));
    test('before the table gives nothing', () => expect(bsText('2020-01-01'), ''));
    test('range in one month', () => expect(bsRange('2027-01-05', '2027-01-07'), 'पुस २१ देखि २३, २०८३'));
  });

  group('Status in Nepal time', () {
    test('closing within 7 days', () {
      final ph = phase(opp(deadline: '2027-01-05'), npt(2027, 1, 2));
      expect(ph.s, 'closing');
      expect(ph.v, 'Closes');
    });
    test('open when the deadline is far', () => expect(phase(opp(deadline: '2027-03-01'), npt(2027, 1, 2)).s, 'open'));
    test('still open at 11 PM on the deadline day', () => expect(phase(opp(deadline: '2027-01-05'), npt(2027, 1, 5, 23)).s, 'closing'));
    test('closed the next morning', () => expect(phase(opp(deadline: '2027-01-05'), npt(2027, 1, 6, 0)).s, 'closed'));
    test('upcoming before it opens', () => expect(phase(opp(opens: '2027-02-01', deadline: '2027-03-01'), npt(2027, 1, 2)).s, 'upcoming'));
    test('live during the event', () => expect(phase(opp(start: '2027-01-01', end: '2027-01-03'), npt(2027, 1, 2)).s, 'live'));
    test('rolling stays rolling', () => expect(phase(opp(base: 'rolling'), npt(2027, 1, 2)).s, 'rolling'));
    test('countdown text', () => expect(countdownText(phase(opp(deadline: '2027-01-05'), npt(2027, 1, 2)), npt(2027, 1, 2)), 'Closes in 3 days'));
  });
}
