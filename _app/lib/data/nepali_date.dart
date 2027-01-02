/// Nepali dates (Bikram Sambat), a copy of assets/js/nepali-date.js.
/// Month lengths for 2082 to 2090 B.S.; dates outside that range return null rather than a guess.
library;

const _firstYear = 2082;
final _firstDay = DateTime.utc(2025, 4, 14); // 1 Baisakh 2082
const _days = [
  [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30], // 2082
  [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30], // 2083
  [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30], // 2084
  [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 30, 30], // 2085
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], // 2086
  [31, 31, 32, 31, 31, 31, 30, 30, 29, 30, 30, 30], // 2087
  [30, 31, 32, 32, 30, 31, 30, 30, 29, 30, 30, 30], // 2088
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], // 2089
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30], // 2090
];
const bsMonthsNe = ['बैशाख', 'जेठ', 'असार', 'साउन', 'भदौ', 'असोज', 'कात्तिक', 'मंसिर', 'पुस', 'माघ', 'फागुन', 'चैत'];
const bsMonthsEn = ['Baisakh', 'Jestha', 'Asar', 'Saun', 'Bhadau', 'Asoj', 'Kartik', 'Mangsir', 'Poush', 'Magh', 'Falgun', 'Chait'];
const _digits = '०१२३४५६७८९';

String nd(int n) => n.toString().split('').map((c) => _digits[int.parse(c)]).join();

class BsDate {
  final int y, m, d; // m: 0 = Baisakh
  const BsDate(this.y, this.m, this.d);
}

BsDate? toBsParts(int y, int m, int d) {
  var left = DateTime.utc(y, m, d).difference(_firstDay).inDays;
  if (left < 0) return null;
  for (var yi = 0; yi < _days.length; yi++) {
    for (var mi = 0; mi < 12; mi++) {
      if (left < _days[yi][mi]) return BsDate(_firstYear + yi, mi, left + 1);
      left -= _days[yi][mi];
    }
  }
  return null;
}

BsDate? toBs(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return toBsParts(y, m, d);
}

/// पुस ४, २०८३
String bsText(String iso) {
  final b = toBs(iso);
  return b == null ? '' : '${bsMonthsNe[b.m]} ${nd(b.d)}, ${nd(b.y)}';
}

/// पुस २३ देखि २५, २०८३
String bsRange(String a, String z) {
  final x = toBs(a), y = toBs(z);
  if (x == null) return '';
  if (y == null || a == z) return bsText(a);
  if (x.y == y.y && x.m == y.m) return '${bsMonthsNe[x.m]} ${nd(x.d)} देखि ${nd(y.d)}, ${nd(x.y)}';
  if (x.y == y.y) return '${bsMonthsNe[x.m]} ${nd(x.d)} देखि ${bsMonthsNe[y.m]} ${nd(y.d)}, ${nd(x.y)}';
  return '${bsText(a)} देखि ${bsText(z)}';
}
