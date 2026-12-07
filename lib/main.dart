import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'data.dart';
import 'native.dart';
import 'reader.dart';
import 'settings.dart';
import 'theme.dart';
import 'zmanim.dart';

final settings = Settings();

/// Text typed into the siddur search (Today's davening buttons fill this in).
final siddurQuery = ValueNotifier<String>('');

/// Today's Hebrew date, loaded once.
Future<Map<String, dynamic>>? _hebToday;
Future<Map<String, dynamic>> hebToday() => _hebToday ??= Hebcal.hebrewDate(DateTime.now());

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  runApp(const TorahDailyApp());
}

class TorahDailyApp extends StatelessWidget {
  const TorahDailyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Torah Daily',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayPage(onOpenSiddur: (q) {
        siddurQuery.value = q;
        setState(() => _tab = 1);
      }),
      const SiddurPage(),
      const TehillimPage(),
      const LearnPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_twilight), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Siddur'),
          NavigationDestination(icon: Icon(Icons.auto_stories), label: 'Tehillim'),
          NavigationDestination(icon: Icon(Icons.school), label: 'Learn'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

// ---------------- helpers ----------------

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m${d.hour < 12 ? 'am' : 'pm'}';
}

String fmtDay(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

String countdown(Period p, DateTime now) {
  if (now.isAfter(p.candles)) return 'Shabbat Shalom! Ends ${fmtTime(p.havdalah)}';
  final diff = p.candles.difference(now);
  if (diff.inDays >= 1) return 'Candle lighting in ${diff.inDays}d ${diff.inHours % 24}h';
  if (diff.inHours >= 1) return 'Candle lighting in ${diff.inHours}h ${diff.inMinutes % 60}m';
  return 'Candle lighting in ${diff.inMinutes}m';
}

Widget sectionTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
      child: Text(t.toUpperCase(),
          style: const TextStyle(color: gold, letterSpacing: 1.6, fontSize: 12, fontWeight: FontWeight.w700)),
    );

void openReader(BuildContext context, String title, String ref,
    {String? banner, List<Highlight> highlights = const [], String? doneLabel, VoidCallback? onDone}) {
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(
            title: title,
            ref: ref,
            showEnglish: settings.showEnglish,
            banner: banner,
            highlights: highlights,
            doneLabel: doneLabel,
            onDone: onDone,
          )));
}

// ---------------- Today ----------------

class TodayPage extends StatefulWidget {
  final void Function(String query) onOpenSiddur;
  const TodayPage({super.key, required this.onOpenSiddur});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  List<Period>? _periods;
  Map<String, dynamic>? _hebDate;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    settings.addListener(_reload);
    _reload();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    settings.removeListener(_reload);
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final h = await hebToday();
      if (mounted) setState(() => _hebDate = h);
    } catch (_) {}
    try {
      final p = await Hebcal.periods(settings);
      await NativeBridge.sync(settings, p);
      if (mounted) setState(() { _periods = p; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn\'t load Shabbat times. Check your connection.');
    }
  }

  Period? get _next {
    final now = DateTime.now();
    for (final p in _periods ?? <Period>[]) {
      if (p.havdalah.isAfter(now)) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final next = _next;
    final z = zmanimFor(DateTime(now.year, now.month, now.day), settings.place.lat, settings.place.lon);
    String t(DateTime? d) => d == null ? '–' : fmtTime(d);

    // which tefillah is now
    String current = 'Maariv';
    if (z.sunrise != null && z.minchaGedola != null && z.sunset != null) {
      if (now.isBefore(z.minchaGedola!) && now.hour >= 3) {
        current = 'Shacharis';
      } else if (now.isBefore(z.sunset!)) {
        current = 'Mincha';
      }
    }

    Widget tefillah(String name, String query, String times) {
      final isNow = name == current;
      return GlassCard(
        onTap: () => widget.onOpenSiddur(query),
        child: Row(children: [
          Icon(Icons.menu_book, color: isNow ? gold : soft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                if (isNow) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(10)),
                    child: const Text('NOW', style: TextStyle(color: navy, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ],
              ]),
              const SizedBox(height: 2),
              Text(times, style: const TextStyle(color: soft)),
            ]),
          ),
          const Icon(Icons.chevron_right),
        ]),
      );
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(fmtDay(now), style: const TextStyle(color: soft, fontSize: 15)),
          const SizedBox(height: 2),
          Text(_hebDate?['text'] ?? '',
              style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
          if ((_hebDate?['hebrew'] ?? '') != '')
            Text(_hebDate!['hebrew'], textDirection: TextDirection.rtl,
                style: const TextStyle(color: gold, fontSize: 18)),
          sectionTitle('Davening today · ${settings.place.name}'),
          tefillah('Shacharis', 'Shacharit', 'Sunrise ${t(z.sunrise)} · latest ${t(z.sofTefillah)}'),
          tefillah('Mincha', 'Minch', 'From ${t(z.minchaGedola)} · before sunset ${t(z.sunset)}'),
          tefillah('Maariv', 'Maariv', 'From nightfall ${t(z.tzeit)}'),
          sectionTitle('This Shabbat'),
          GlassCard(
            child: _error != null
                ? Text(_error!)
                : next == null
                    ? const Center(child: CircularProgressIndicator())
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(next.title,
                              style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 12),
                          _timeRow(Icons.local_fire_department, 'Candle lighting',
                              '${fmtDay(next.candles)}  ${fmtTime(next.candles)}'),
                          const SizedBox(height: 8),
                          _timeRow(Icons.nightlight_round, 'Havdalah',
                              '${fmtDay(next.havdalah)}  ${fmtTime(next.havdalah)}'),
                          const SizedBox(height: 12),
                          Text(countdown(next, now), style: const TextStyle(color: soft)),
                        ],
                      ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text('Latest Shacharis is the GRA time (4 halachic hours after sunrise).',
                style: TextStyle(color: soft, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _timeRow(IconData icon, String label, String value) => Row(children: [
        Icon(icon, color: gold, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(color: soft))),
        Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      ]);
}

// ---------------- Siddur ----------------

/// Today's Shemoneh Esrei changes (rain or dew) for the chosen nusach.
class AmidahToday {
  final String banner;
  final List<Highlight> highlights;
  AmidahToday(this.banner, this.highlights);
}

AmidahToday amidahToday(Season s, bool ashkenaz) {
  final lines = <String>[];
  final h = <Highlight>[];
  if (s.geshem) {
    lines.add('Winter: say מַשִּׁיב הָרוּחַ וּמוֹרִיד הַגֶּשֶׁם');
    h.add(const Highlight('מוריד הגשם', true));
    h.add(const Highlight('מוריד הטל', false));
  } else if (ashkenaz) {
    lines.add('Summer: don\'t say מוֹרִיד הַגֶּשֶׁם (Ashkenaz says nothing in its place)');
    h.add(const Highlight('מוריד הגשם', false));
  } else {
    lines.add('Summer: say מוֹרִיד הַטָּל, not מוֹרִיד הַגֶּשֶׁם');
    h.add(const Highlight('מוריד הטל', true));
    h.add(const Highlight('מוריד הגשם', false));
  }
  if (s.talUmatar) {
    lines.add('Say וְתֵן טַל וּמָטָר לִבְרָכָה (rain), not וְתֵן בְּרָכָה');
    h.add(const Highlight('טל ומטר', true));
    h.add(const Highlight('ותן ברכה', false));
  } else {
    lines.add('Say וְתֵן בְּרָכָה, not וְתֵן טַל וּמָטָר');
    h.add(const Highlight('ותן ברכה', true));
    h.add(const Highlight('טל ומטר', false));
  }
  return AmidahToday('Today in Shemoneh Esrei:\n• ${lines.join('\n• ')}', h);
}

bool _isAmidah(List<String> path) => path.any((p) {
      final l = p.toLowerCase();
      return l.contains('amid') || l.contains('shemoneh') || l.contains('shmoneh');
    });

class SiddurPage extends StatefulWidget {
  const SiddurPage({super.key});
  @override
  State<SiddurPage> createState() => _SiddurPageState();
}

class _SiddurPageState extends State<SiddurPage> {
  Season? _season;

  @override
  void initState() {
    super.initState();
    settings.addListener(_changed);
    hebToday().then((h) {
      if (mounted) {
        setState(() => _season = seasonFor(DateTime.now(), (h['month'] ?? '') as String, (h['day'] ?? 1) as int));
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    settings.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final n = settings.nusach;
    final amidah = _season == null ? null : amidahToday(_season!, settings.nusachIndex == 0);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: DropdownButtonFormField<int>(
          key: ValueKey('nusach-${settings.nusachIndex}'),
          initialValue: settings.nusachIndex,
          decoration: const InputDecoration(labelText: 'Nusach', border: OutlineInputBorder()),
          items: [
            for (var i = 0; i < nusachim.length; i++)
              DropdownMenuItem(value: i, child: Text(nusachim[i].name)),
          ],
          onChanged: (i) => settings.update(nusachIndex: i),
        ),
      ),
      if (n.note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(n.note, style: const TextStyle(color: soft)),
        ),
      Expanded(
        child: n.sefariaTitle == null
            ? const SizedBox()
            : SiddurTree(key: ValueKey(n.sefariaTitle), book: n.sefariaTitle!, amidah: amidah),
      ),
    ]);
  }
}

class _Entry {
  final List<String> path;
  final String he;
  final Map<String, dynamic> node;
  _Entry(this.path, this.he, this.node);
}

/// Loads the siddur's contents from Sefaria, with search, and lets you drill in.
class SiddurTree extends StatefulWidget {
  final String book;
  final AmidahToday? amidah;
  const SiddurTree({super.key, required this.book, this.amidah});
  @override
  State<SiddurTree> createState() => _SiddurTreeState();
}

class _SiddurTreeState extends State<SiddurTree> {
  late Future<Map<String, dynamic>> _future;
  final _search = TextEditingController();
  List<_Entry> _all = [];

  @override
  void initState() {
    super.initState();
    _future = Sefaria.index(widget.book);
    _search.text = siddurQuery.value;
    siddurQuery.addListener(_fromToday);
  }

  @override
  void dispose() {
    siddurQuery.removeListener(_fromToday);
    _search.dispose();
    super.dispose();
  }

  void _fromToday() => setState(() => _search.text = siddurQuery.value);

  void _flatten(List<Map<String, dynamic>> nodes, List<String> path) {
    for (final node in nodes) {
      if (node['default'] == true) {
        _flatten(_children(node), path);
        continue;
      }
      final p = [...path, nodeTitle(node, 'en')];
      _all.add(_Entry(p, nodeTitle(node, 'he'), node));
      _flatten(_children(node), p);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError || snap.data == null) {
          return const Center(child: Text('Couldn\'t load the siddur. Check your connection.'));
        }
        final schema = snap.data!['schema'] as Map<String, dynamic>;
        if (_all.isEmpty) _flatten(_children(schema), const []);
        final q = _search.text.trim().toLowerCase();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search the siddur (e.g. Ashrei, Aleinu, ברכת המזון)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          siddurQuery.value = '';
                          setState(() => _search.clear());
                        },
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Expanded(
            child: q.isEmpty
                ? NodeList(book: widget.book, path: const [], nodes: _children(schema), amidah: widget.amidah)
                : _results(q),
          ),
        ]);
      },
    );
  }

  Widget _results(String q) {
    final hits = _all
        .where((e) => e.path.join(' ').toLowerCase().contains(q) || e.he.contains(q))
        .take(150)
        .toList();
    if (hits.isEmpty) return const Center(child: Text('Nothing found'));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: hits.length,
      itemBuilder: (context, i) {
        final e = hits[i];
        final kids = _children(e.node);
        return GlassCard(
          onTap: () => openNode(context, widget.book, e.path, e.node, widget.amidah),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.path.last, style: const TextStyle(fontSize: 16)),
                if (e.path.length > 1)
                  Text(e.path.sublist(0, e.path.length - 1).join(' › '),
                      style: const TextStyle(color: soft, fontSize: 12)),
              ]),
            ),
            if (e.he.isNotEmpty)
              Text(e.he, textDirection: TextDirection.rtl, style: const TextStyle(color: gold, fontSize: 15)),
            const SizedBox(width: 6),
            Icon(kids.isNotEmpty ? Icons.chevron_right : Icons.menu_book, size: 20, color: soft),
          ]),
        );
      },
    );
  }
}

List<Map<String, dynamic>> _children(Map<String, dynamic> node) =>
    ((node['nodes'] as List?) ?? []).cast<Map<String, dynamic>>();

String nodeTitle(Map<String, dynamic> node, String lang) {
  final titles = ((node['titles'] as List?) ?? []).cast<Map<String, dynamic>>();
  for (final t in titles) {
    if (t['lang'] == lang && t['primary'] == true) return t['text'] as String;
  }
  for (final t in titles) {
    if (t['lang'] == lang) return t['text'] as String;
  }
  return (node['title'] ?? node['key'] ?? '') as String;
}

void openNode(BuildContext context, String book, List<String> path, Map<String, dynamic> node, AmidahToday? amidah) {
  final kids = _children(node);
  final title = path.isEmpty ? book : path.last;
  if (kids.isNotEmpty) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: NodeList(book: book, path: path, nodes: kids, amidah: amidah),
      ),
    ));
  } else {
    final ref = [book, ...path].join(', ');
    final isAmidah = amidah != null && _isAmidah(path);
    openReader(context, title, ref,
        banner: isAmidah ? amidah!.banner : null, highlights: isAmidah ? amidah!.highlights : const []);
  }
}

class NodeList extends StatelessWidget {
  final String book;
  final List<String> path;
  final List<Map<String, dynamic>> nodes;
  final AmidahToday? amidah;
  const NodeList({super.key, required this.book, required this.path, required this.nodes, this.amidah});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: nodes.length,
      itemBuilder: (context, i) {
        final node = nodes[i];
        final isDefault = node['default'] == true;
        final en = isDefault ? '' : nodeTitle(node, 'en');
        final he = isDefault ? '' : nodeTitle(node, 'he');
        final newPath = isDefault ? path : [...path, en];
        final kids = _children(node);
        return GlassCard(
          onTap: () => openNode(context, book, newPath, node, amidah),
          child: Row(children: [
            Expanded(child: Text(en.isEmpty ? 'Open' : en, style: const TextStyle(fontSize: 16))),
            if (he.isNotEmpty)
              Text(he, textDirection: TextDirection.rtl, style: const TextStyle(color: gold, fontSize: 16)),
            const SizedBox(width: 6),
            Icon(kids.isNotEmpty ? Icons.chevron_right : Icons.menu_book, size: 20, color: soft),
          ]),
        );
      },
    );
  }
}

// ---------------- Tehillim ----------------

/// Which perakim are in a Sefaria ref like "Psalms 1-9" or "Psalms 119:1-96".
List<int> perakimIn(String ref) {
  final r = ref.replaceFirst('Psalms ', '');
  if (r.contains(':')) return [int.parse(r.split(':').first)];
  final parts = r.split('-').map(int.parse).toList();
  if (parts.length == 1) return parts;
  return [for (var i = parts[0]; i <= parts[1]; i++) i];
}

class TehillimPage extends StatefulWidget {
  const TehillimPage({super.key});
  @override
  State<TehillimPage> createState() => _TehillimPageState();
}

class _TehillimPageState extends State<TehillimPage> {
  int? _hebDay;
  Set<int> _done = {};

  @override
  void initState() {
    super.initState();
    hebToday().then((h) {
      if (mounted) setState(() => _hebDay = h['day'] as int?);
    }).catchError((_) {});
    SharedPreferences.getInstance().then((p) {
      final list = p.getStringList('tehillim_done') ?? [];
      if (mounted) setState(() => _done = list.map(int.parse).toSet());
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('tehillim_done', _done.map((e) => '$e').toList());
  }

  void _mark(List<int> perakim) {
    setState(() => _done.addAll(perakim));
    _save();
  }

  void _toggle(int i) {
    setState(() => _done.contains(i) ? _done.remove(i) : _done.add(i));
    _save();
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Start again?'),
        content: const Text('This clears all your ticks so you can say Tehillim from the start.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Start again')),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _done.clear());
      _save();
    }
  }

  void _open(String title, String ref) {
    final perakim = perakimIn(ref);
    openReader(context, title, ref,
        doneLabel: perakim.length == 1 ? 'Said it – tick perek ${perakim.first}' : 'Said them – tick all ${perakim.length}',
        onDone: () => _mark(perakim));
  }

  @override
  Widget build(BuildContext context) {
    final weekly = weeklyTehillim[DateTime.now().weekday]!;
    final monthly = _hebDay == null ? null : monthlyTehillim[_hebDay!];
    final count = _done.length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        sectionTitle('Today'),
        if (monthly != null)
          GlassCard(
            onTap: () => _open('Tehillim · day $_hebDay', monthly),
            child: _row('Monthly cycle · day $_hebDay', monthly.replaceAll('Psalms', 'Perakim'),
                _hebDay == 29 ? 'If this month has 29 days, also say 145-150.' : null),
          ),
        GlassCard(
          onTap: () => _open('Tehillim · weekly', weekly),
          child: _row('Weekly cycle', weekly.replaceAll('Psalms', 'Perakim'), null),
        ),
        sectionTitle('My progress'),
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$count of 150 said', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: count / 150,
              minHeight: 8,
              color: Colors.green,
              backgroundColor: navy,
            ),
            const SizedBox(height: 8),
            Text(
                count == 150
                    ? 'Mazal tov, you\'ve finished all of Tehillim!'
                    : 'Tap a perek to say it, then tap the tick at the bottom. Long-press a number to tick or untick it.',
                style: const TextStyle(color: soft, fontSize: 12)),
            if (count == 150) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                  onPressed: _reset, icon: const Icon(Icons.restart_alt), label: const Text('Start again')),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (var i = 1; i <= 150; i++)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open('Tehillim $i', 'Psalms $i'),
                onLongPress: () => _toggle(i),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _done.contains(i) ? Colors.green.shade700 : navyLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _done.contains(i)
                      ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.check, size: 14),
                          Text('$i', style: const TextStyle(fontSize: 12)),
                        ])
                      : Text('$i'),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _row(String label, String value, String? note) => Row(children: [
        const Icon(Icons.auto_stories, color: gold),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: soft, fontSize: 13)),
            Text(value, style: const TextStyle(fontSize: 17)),
            if (note != null) Text(note, style: const TextStyle(color: soft, fontSize: 12)),
          ]),
        ),
        const Icon(Icons.chevron_right),
      ]);
}

// ---------------- Learn ----------------

class LearnPage extends StatefulWidget {
  const LearnPage({super.key});
  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = Sefaria.calendar();
  }

  static const _starters = [
    ['Pirkei Avot', 'Ethics of the Fathers, chapter 1', 'Pirkei Avot 1'],
    ['Shema', 'The words we say morning and night', 'Deuteronomy 6:4-9'],
    ['Shabbat', 'Where Shabbat begins', 'Genesis 2:1-3'],
    ['Kitzur Shulchan Aruch', 'Practical halacha: waking up', 'Kitzur Shulchan Arukh 1'],
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        sectionTitle('Today\'s learning'),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                  padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            }
            final items = snap.data ?? [];
            if (items.isEmpty) return const Text('Couldn\'t load today\'s learning.');
            return Column(children: [
              for (final item in items)
                GlassCard(
                  onTap: () => openReader(context, item['title']?['en'] ?? '', item['ref'] ?? ''),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item['title']?['en'] ?? '', style: const TextStyle(color: soft, fontSize: 13)),
                        Text(item['displayValue']?['en'] ?? '', style: const TextStyle(fontSize: 16)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right),
                  ]),
                ),
            ]);
          },
        ),
        sectionTitle('Good places to start'),
        for (final s in _starters)
          GlassCard(
            onTap: () => openReader(context, s[0], s[2]),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s[0], style: const TextStyle(fontSize: 16)),
                  Text(s[1], style: const TextStyle(color: soft, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
      ],
    );
  }
}

// ---------------- Settings ----------------

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    settings.addListener(_changed);
  }

  @override
  void dispose() {
    settings.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        sectionTitle('Shabbat times'),
        DropdownButtonFormField<int>(
          key: ValueKey('place-${settings.placeIndex}'),
          initialValue: settings.placeIndex,
          decoration: const InputDecoration(labelText: 'Location', border: OutlineInputBorder()),
          items: [
            for (var i = 0; i < places.length; i++) DropdownMenuItem(value: i, child: Text(places[i].name)),
          ],
          onChanged: (i) => settings.update(placeIndex: i),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: candleOptions.contains(settings.candleMins) ? settings.candleMins : 18,
          decoration: const InputDecoration(
              labelText: 'Candle lighting (minutes before sunset)', border: OutlineInputBorder()),
          items: [
            for (final m in candleOptions) DropdownMenuItem(value: m, child: Text('$m minutes')),
          ],
          onChanged: (m) => settings.update(candleMins: m),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: havdalahOptions.containsKey(settings.havdalah) ? settings.havdalah : 0,
          decoration: const InputDecoration(labelText: 'Shabbat ends (havdalah)', border: OutlineInputBorder()),
          items: [
            for (final e in havdalahOptions.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (m) => settings.update(havdalah: m),
        ),
        const Padding(
          padding: EdgeInsets.all(6),
          child: Text('Times are calculated from sunset. If your shul uses a printed luach, '
              'pick the settings that match it.', style: TextStyle(color: soft, fontSize: 12)),
        ),
        sectionTitle('Siddur'),
        DropdownButtonFormField<int>(
          key: ValueKey('nusach-${settings.nusachIndex}'),
          initialValue: settings.nusachIndex,
          decoration: const InputDecoration(labelText: 'Nusach', border: OutlineInputBorder()),
          items: [
            for (var i = 0; i < nusachim.length; i++) DropdownMenuItem(value: i, child: Text(nusachim[i].name)),
          ],
          onChanged: (i) => settings.update(nusachIndex: i),
        ),
        SwitchListTile(
          title: const Text('Show English translation'),
          value: settings.showEnglish,
          onChanged: (v) => settings.update(showEnglish: v),
        ),
        sectionTitle('Lock screen'),
        SwitchListTile(
          title: const Text('Davening times on lock screen'),
          subtitle: const Text('Sets a lock screen wallpaper with today\'s davening times, updated every day. '
              'On Fridays and Erev Yom Tov it shows candle lighting and havdalah instead.'),
          value: settings.autoWallpaper,
          onChanged: (v) async {
            await settings.update(autoWallpaper: v);
            if (v) await NativeBridge.setWallpaperNow();
          },
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.wallpaper),
          label: const Text('Update lock screen now'),
          onPressed: () async {
            final ok = await NativeBridge.setWallpaperNow();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(ok ? 'Lock screen updated' : 'Couldn\'t set the lock screen wallpaper')));
          },
        ),
        SwitchListTile(
          title: const Text('Friday candle lighting reminder'),
          subtitle: const Text('A notification on Friday (and Erev Yom Tov) with the time.'),
          value: settings.fridayNotify,
          onChanged: (v) async {
            await settings.update(fridayNotify: v);
            if (v) await NativeBridge.requestNotifications();
          },
        ),
        const Padding(
          padding: EdgeInsets.all(6),
          child: Text('The lock screen and reminder update by themselves in the background. '
              'If your phone\'s battery saver stops them, set Torah Daily to "Don\'t optimise" in battery settings.',
              style: TextStyle(color: soft, fontSize: 12)),
        ),
        sectionTitle('About'),
        const Padding(
          padding: EdgeInsets.all(6),
          child: Text('Times by Hebcal.com (CC BY 4.0). Texts from Sefaria.org.',
              style: TextStyle(color: soft, fontSize: 12)),
        ),
      ],
    );
  }
}
