import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'data.dart';
import 'native.dart';
import 'reader.dart';
import 'settings.dart';
import 'theme.dart';

final settings = Settings();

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
      TodayPage(onOpenSiddur: () => setState(() => _tab = 1)),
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

void openReader(BuildContext context, String title, String ref) {
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(title: title, ref: ref, showEnglish: settings.showEnglish)));
}

// ---------------- Today ----------------

class TodayPage extends StatefulWidget {
  final VoidCallback onOpenSiddur;
  const TodayPage({super.key, required this.onOpenSiddur});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  List<Period>? _periods;
  Map<String, dynamic>? _hebDate;
  List<Map<String, dynamic>>? _learning;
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
      final p = await Hebcal.periods(settings);
      await NativeBridge.sync(settings, p);
      if (mounted) setState(() { _periods = p; _error = null; });
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn\'t load Shabbat times. Check your connection.');
    }
    try {
      final h = await Hebcal.hebrewDate(DateTime.now());
      if (mounted) setState(() => _hebDate = h);
    } catch (_) {}
    try {
      final l = await Sefaria.calendar();
      if (mounted) setState(() => _learning = l);
    } catch (_) {}
  }

  Period? get _next {
    final now = DateTime.now();
    for (final p in _periods ?? <Period>[]) {
      if (p.havdalah.isAfter(now)) return p;
    }
    return null;
  }

  String _tefillahNow() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Shacharit';
    if (h < 16) return 'Mincha';
    return 'Maariv';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final next = _next;
    final q = quoteForDate(now);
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
          sectionTitle('This Shabbat · ${settings.place.name}'),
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
          sectionTitle('Words for today'),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('"${q.text}"',
                  style: const TextStyle(fontSize: 19, height: 1.4, fontStyle: FontStyle.italic)),
              const SizedBox(height: 8),
              Text(q.source, style: const TextStyle(color: gold)),
            ]),
          ),
          sectionTitle('Daven'),
          GlassCard(
            onTap: widget.onOpenSiddur,
            child: Row(children: [
              const Icon(Icons.menu_book, color: gold),
              const SizedBox(width: 12),
              Expanded(child: Text('Time for ${_tefillahNow()} · ${settings.nusach.name}',
                  style: const TextStyle(fontSize: 16))),
              const Icon(Icons.chevron_right),
            ]),
          ),
          if ((_learning ?? []).isNotEmpty) ...[
            sectionTitle('A little learning'),
            for (final item in _learning!.take(4))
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
          ],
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

class SiddurPage extends StatefulWidget {
  const SiddurPage({super.key});
  @override
  State<SiddurPage> createState() => _SiddurPageState();
}

class _SiddurPageState extends State<SiddurPage> {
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
    final n = settings.nusach;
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
            : SiddurTree(key: ValueKey(n.sefariaTitle), book: n.sefariaTitle!),
      ),
    ]);
  }
}

/// Loads the siddur's table of contents from Sefaria and lets you drill in.
class SiddurTree extends StatefulWidget {
  final String book;
  const SiddurTree({super.key, required this.book});
  @override
  State<SiddurTree> createState() => _SiddurTreeState();
}

class _SiddurTreeState extends State<SiddurTree> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = Sefaria.index(widget.book);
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
        return NodeList(book: widget.book, path: const [], nodes: _children(schema));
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

class NodeList extends StatelessWidget {
  final String book;
  final List<String> path;
  final List<Map<String, dynamic>> nodes;
  const NodeList({super.key, required this.book, required this.path, required this.nodes});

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
          onTap: () {
            if (kids.isNotEmpty) {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(en)),
                  body: NodeList(book: book, path: newPath, nodes: kids),
                ),
              ));
            } else {
              final ref = [book, ...newPath].join(', ');
              openReader(context, en.isEmpty ? book : en, ref);
            }
          },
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

class TehillimPage extends StatefulWidget {
  const TehillimPage({super.key});
  @override
  State<TehillimPage> createState() => _TehillimPageState();
}

class _TehillimPageState extends State<TehillimPage> {
  int? _hebDay;

  @override
  void initState() {
    super.initState();
    Hebcal.hebrewDate(DateTime.now()).then((h) {
      if (mounted) setState(() => _hebDay = h['day'] as int?);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final weekly = weeklyTehillim[DateTime.now().weekday]!;
    final monthly = _hebDay == null ? null : monthlyTehillim[_hebDay!];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        sectionTitle('Today'),
        if (monthly != null)
          GlassCard(
            onTap: () => openReader(context, 'Tehillim · day $_hebDay', monthly),
            child: _row('Monthly cycle · day $_hebDay', monthly.replaceAll('Psalms', 'Perakim'),
                _hebDay == 29 ? 'If this month has 29 days, also say 145-150.' : null),
          ),
        GlassCard(
          onTap: () => openReader(context, 'Tehillim · weekly', weekly),
          child: _row('Weekly cycle', weekly.replaceAll('Psalms', 'Perakim'), null),
        ),
        sectionTitle('Say one perek'),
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
                onTap: () => openReader(context, 'Tehillim $i', 'Psalms $i'),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: navyLight, borderRadius: BorderRadius.circular(12)),
                  child: Text('$i'),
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
          title: const Text('Shabbat times on lock screen'),
          subtitle: const Text('Sets a lock screen wallpaper with this week\'s times and a quote, '
              'and updates it each week.'),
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
          child: Text('Tip: add the "Torah Daily" widget to your home screen. It keeps the '
              'lock screen and reminders up to date in the background.',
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
