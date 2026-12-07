import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'settings.dart';

/// Fetch JSON, caching the last good copy so things work offline.
Future<dynamic> getJson(String url) async {
  final prefs = await SharedPreferences.getInstance();
  final key = 'cache:$url';
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) {
      final body = utf8.decode(r.bodyBytes);
      await prefs.setString(key, body);
      return jsonDecode(body);
    }
  } catch (_) {}
  final cached = prefs.getString(key);
  if (cached != null) return jsonDecode(cached);
  throw Exception('No connection and nothing saved yet.');
}

String _d(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// One Shabbat or Yom Tov, from first candle lighting to havdalah.
class Period {
  final String title;
  final DateTime candles;
  final DateTime havdalah;
  Period(this.title, this.candles, this.havdalah);

  Map<String, dynamic> toJson() => {
        'title': title,
        'candles': candles.millisecondsSinceEpoch,
        'havdalah': havdalah.millisecondsSinceEpoch,
      };
}

class Hebcal {
  /// About a year of Shabbat / Yom Tov times for the chosen place and minhag.
  static Future<List<Period>> periods(Settings s) async {
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 7));
    final end = now.add(const Duration(days: 380));
    final hav = s.havdalah == 0 ? 'M=on' : 'm=${s.havdalah}';
    final url = 'https://www.hebcal.com/hebcal?v=1&cfg=json&maj=on&min=off&mod=off'
        '&nx=off&ss=off&mf=off&c=on&s=on&geo=pos&latitude=${s.place.lat}'
        '&longitude=${s.place.lon}&tzid=Europe/London&b=${s.candleMins}&$hav'
        '&start=${_d(start)}&end=${_d(end)}';
    final json = await getJson(url);
    final items = (json['items'] as List).cast<Map<String, dynamic>>();

    final parshiot = <String, String>{};
    for (final it in items) {
      if (it['category'] == 'parashat') {
        parshiot[(it['date'] as String).substring(0, 10)] = it['title'] as String;
      }
    }

    final out = <Period>[];
    DateTime? open;
    String title = '';
    for (final it in items) {
      final cat = it['category'];
      if (cat == 'candles' && open == null) {
        open = DateTime.parse(it['date'] as String).toLocal();
        final memo = (it['memo'] ?? '') as String;
        final shabbatDay = _d(open.add(const Duration(days: 1)));
        title = memo.isNotEmpty ? memo : (parshiot[shabbatDay] ?? 'Shabbat');
      } else if (cat == 'havdalah' && open != null) {
        out.add(Period(title, open, DateTime.parse(it['date'] as String).toLocal()));
        open = null;
      }
    }
    return out;
  }

  /// Hebrew date for today, e.g. {day: 7, text: "7 Kislev 5787", hebrew: "..."}.
  static Future<Map<String, dynamic>> hebrewDate(DateTime d) async {
    final json = await getJson(
        'https://www.hebcal.com/converter?cfg=json&gy=${d.year}&gm=${d.month}&gd=${d.day}&g2h=1');
    return {
      'day': json['hd'],
      'month': json['hm'],
      'text': '${json['hd']} ${json['hm']} ${json['hy']}',
      'hebrew': json['hebrew'] ?? '',
    };
  }
}

class Sefaria {
  static const base = 'https://www.sefaria.org';

  static Future<Map<String, dynamic>> index(String title) async {
    final json = await getJson('$base/api/v2/raw/index/${Uri.encodeComponent(title.replaceAll(' ', '_'))}');
    return json as Map<String, dynamic>;
  }

  /// Returns pairs of (hebrew, english) paragraphs.
  static Future<List<List<String>>> text(String ref) async {
    final url = '$base/api/v3/texts/${Uri.encodeComponent(ref)}'
        '?version=hebrew&version=english&return_format=text_only';
    final json = await getJson(url);
    final versions = (json['versions'] as List? ?? []).cast<Map<String, dynamic>>();
    List<String> he = [];
    List<String> en = [];
    for (final v in versions) {
      final flat = <String>[];
      _flatten(v['text'], flat);
      if (v['language'] == 'he' && he.isEmpty) he = flat;
      if (v['language'] == 'en' && en.isEmpty) en = flat;
    }
    final n = he.length > en.length ? he.length : en.length;
    return [
      for (var i = 0; i < n; i++) [i < he.length ? he[i] : '', i < en.length ? en[i] : '']
    ];
  }

  static void _flatten(dynamic t, List<String> out) {
    if (t is String) {
      final s = t.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      if (s.isNotEmpty) out.add(s);
    } else if (t is List) {
      for (final x in t) {
        _flatten(x, out);
      }
    }
  }

  /// Today's learning (parsha, haftarah, Daf Yomi, Rambam etc).
  static Future<List<Map<String, dynamic>>> calendar() async {
    final json = await getJson('$base/api/calendars?timezone=Europe/London&diaspora=1');
    return (json['calendar_items'] as List).cast<Map<String, dynamic>>();
  }
}
