import 'dart:math' as math;

/// Davening times for one day, worked out from the sun (NOAA formula, GRA hours).
class DayZmanim {
  final DateTime date;
  final DateTime? sunrise; // netz
  final DateTime? sofTefillah; // latest Shacharis (GRA)
  final DateTime? minchaGedola;
  final DateTime? sunset; // shkiah
  final DateTime? tzeit; // nightfall, 8.5 degrees

  DayZmanim(this.date, this.sunrise, this.sofTefillah, this.minchaGedola, this.sunset, this.tzeit);

  Map<String, dynamic> toJson() => {
        'date': '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'netz': sunrise?.millisecondsSinceEpoch,
        'sofTefillah': sofTefillah?.millisecondsSinceEpoch,
        'minchaGedola': minchaGedola?.millisecondsSinceEpoch,
        'shkiah': sunset?.millisecondsSinceEpoch,
        'tzeit': tzeit?.millisecondsSinceEpoch,
      };
}

double _r(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// Returns [rise, set] in minutes after midnight UTC for the sun at [zenith] degrees,
/// or null when the sun never reaches that angle that day.
List<double>? _sun(DateTime day, double lat, double lon, double zenith) {
  final y = day.year, m = day.month, d = day.day;
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  final jd = d + (153 * mm + 2) ~/ 5 + 365 * yy + yy ~/ 4 - yy ~/ 100 + yy ~/ 400 - 32045;
  final t = (jd - 2451545) / 36525;
  final l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)) % 360;
  final mAnom = 357.52911 + t * (35999.05029 - 0.0001537 * t);
  final e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
  final c = math.sin(_r(mAnom)) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
      math.sin(_r(2 * mAnom)) * (0.019993 - 0.000101 * t) +
      math.sin(_r(3 * mAnom)) * 0.000289;
  final om = 125.04 - 1934.136 * t;
  final lam = l0 + c - 0.00569 - 0.00478 * math.sin(_r(om));
  final eps = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60 +
      0.00256 * math.cos(_r(om));
  final dec = math.asin(math.sin(_r(eps)) * math.sin(_r(lam)));
  final yv = math.pow(math.tan(_r(eps) / 2), 2).toDouble();
  final eq = 4 *
      _deg(yv * math.sin(2 * _r(l0)) -
          2 * e * math.sin(_r(mAnom)) +
          4 * e * yv * math.sin(_r(mAnom)) * math.cos(2 * _r(l0)) -
          0.5 * yv * yv * math.sin(4 * _r(l0)) -
          1.25 * e * e * math.sin(2 * _r(mAnom)));
  final noon = 720 - 4 * lon - eq;
  final x = math.cos(_r(zenith)) / (math.cos(_r(lat)) * math.cos(dec)) - math.tan(_r(lat)) * math.tan(dec);
  if (x < -1 || x > 1) return null;
  final ha = _deg(math.acos(x));
  return [noon - 4 * ha, noon + 4 * ha];
}

DateTime _at(DateTime day, double minutesUtc) =>
    DateTime.utc(day.year, day.month, day.day).add(Duration(seconds: (minutesUtc * 60).round())).toLocal();

DayZmanim zmanimFor(DateTime day, double lat, double lon) {
  final rs = _sun(day, lat, lon, 90.833);
  final night = _sun(day, lat, lon, 98.5);
  if (rs == null) return DayZmanim(day, null, null, null, null, null);
  final rise = _at(day, rs[0]);
  final sset = _at(day, rs[1]);
  final hour = sset.difference(rise).inSeconds / 12.0; // one sha'ah zmanis, in seconds
  DateTime plus(double hours) => rise.add(Duration(seconds: (hour * hours).round()));
  return DayZmanim(
    day,
    rise,
    plus(4),
    plus(6.5),
    sset,
    night == null ? null : _at(day, night[1]),
  );
}

/// Zmanim from today for [days] days.
List<DayZmanim> zmanimRange(double lat, double lon, {int days = 400}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day);
  return [for (var i = 0; i < days; i++) zmanimFor(DateTime(start.year, start.month, start.day + i), lat, lon)];
}

/// What to say in Shemoneh Esrei today (diaspora).
class Season {
  final bool geshem; // mashiv haruach u'morid hageshem (winter)
  final bool talUmatar; // v'sen tal u'matar (from Dec 4/5 until Pesach)
  Season(this.geshem, this.talUmatar);
}

const _winterMonths = ['Cheshvan', 'Kislev', 'Tevet', "Sh'vat", 'Adar', 'Adar I', 'Adar II'];

Season seasonFor(DateTime now, String hebMonth, int hebDay) {
  final geshem = (hebMonth == 'Tishrei' && hebDay >= 22) ||
      _winterMonths.contains(hebMonth) ||
      (hebMonth == 'Nisan' && hebDay < 15);
  // Tal u'matar starts at Maariv on 4 December (5 December when the next February has 29 days).
  final nextYear = now.year + 1;
  final leap = (nextYear % 4 == 0 && nextYear % 100 != 0) || nextYear % 400 == 0;
  final startDay = leap ? 5 : 4;
  final beforePesach = !(hebMonth == 'Nisan' && hebDay >= 15) &&
      !['Iyyar', 'Sivan', 'Tamuz', 'Av', 'Elul', 'Tishrei', 'Cheshvan'].contains(hebMonth);
  bool tal;
  if (now.month == 12) {
    tal = now.day > startDay || (now.day == startDay && now.hour >= 16);
  } else if (now.month <= 4) {
    tal = beforePesach;
  } else {
    tal = false;
  }
  return Season(geshem, tal);
}
