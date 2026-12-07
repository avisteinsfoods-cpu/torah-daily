import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// A phrase to mark in the text: [say] true = say this today, false = not today.
class Highlight {
  final String phrase; // Hebrew without nikkud
  final bool say;
  const Highlight(this.phrase, this.say);
}

/// Shows any Sefaria text (siddur section, tehillim, parsha...).
class ReaderScreen extends StatefulWidget {
  final String title;
  final String ref;
  final bool showEnglish;
  final String? banner;
  final List<Highlight> highlights;
  final String? doneLabel;
  final VoidCallback? onDone;
  const ReaderScreen({
    super.key,
    required this.title,
    required this.ref,
    required this.showEnglish,
    this.banner,
    this.highlights = const [],
    this.doneLabel,
    this.onDone,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

bool _isMark(int c) => c >= 0x0591 && c <= 0x05C7 && c != 0x05BE && c != 0x05C0 && c != 0x05C3 && c != 0x05C6;

/// Builds the Hebrew paragraph with today's phrases marked.
TextSpan hebrewSpan(String text, List<Highlight> highlights, TextStyle base) {
  if (highlights.isEmpty) return TextSpan(text: text, style: base);
  final stripped = StringBuffer();
  final map = <int>[];
  final units = text.codeUnits;
  for (var i = 0; i < units.length; i++) {
    final c = units[i];
    if (_isMark(c)) continue;
    stripped.writeCharCode(c == 0x05BE ? 0x20 : c);
    map.add(i);
  }
  final s = stripped.toString();
  final marks = List<int>.filled(units.length, 0); // 0 none, 1 say, 2 don't say
  for (final h in highlights) {
    var from = 0;
    while (true) {
      final i = s.indexOf(h.phrase, from);
      if (i < 0) break;
      final start = map[i];
      var end = map[i + h.phrase.length - 1] + 1;
      while (end < units.length && _isMark(units[end])) {
        end++;
      }
      for (var k = start; k < end; k++) {
        marks[k] = h.say ? 1 : 2;
      }
      from = i + h.phrase.length;
    }
  }
  final spans = <TextSpan>[];
  var i = 0;
  while (i < units.length) {
    final m = marks[i];
    var j = i;
    while (j < units.length && marks[j] == m) {
      j++;
    }
    final piece = String.fromCharCodes(units.sublist(i, j));
    TextStyle style = base;
    if (m == 1) style = base.copyWith(color: navy, backgroundColor: gold);
    if (m == 2) style = base.copyWith(color: soft.withValues(alpha: 0.5), decoration: TextDecoration.lineThrough);
    spans.add(TextSpan(text: piece, style: style));
    i = j;
  }
  return TextSpan(children: spans);
}

class _ReaderScreenState extends State<ReaderScreen> {
  late Future<List<List<String>>> _future;
  late bool _english;
  double _size = 24;

  @override
  void initState() {
    super.initState();
    _english = widget.showEnglish;
    _future = Sefaria.text(widget.ref);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Smaller text',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => setState(() => _size = (_size - 2).clamp(16, 40)),
          ),
          IconButton(
            tooltip: 'Bigger text',
            icon: const Icon(Icons.text_increase),
            onPressed: () => setState(() => _size = (_size + 2).clamp(16, 40)),
          ),
          IconButton(
            tooltip: 'English on/off',
            icon: Icon(Icons.translate, color: _english ? gold : soft),
            onPressed: () => setState(() => _english = !_english),
          ),
        ],
      ),
      body: FutureBuilder<List<List<String>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || (snap.data ?? []).isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Couldn\'t load this text. Check your connection and try again.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          final rows = snap.data!;
          final hasBanner = widget.banner != null;
          final hasDone = widget.onDone != null;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            itemCount: rows.length + (hasBanner ? 1 : 0) + (hasDone ? 1 : 0),
            itemBuilder: (context, index) {
              if (hasBanner && index == 0) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.15),
                    border: Border.all(color: gold),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(widget.banner!, style: const TextStyle(fontSize: 15, height: 1.5)),
                );
              }
              final i = index - (hasBanner ? 1 : 0);
              if (i >= rows.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: Text(widget.doneLabel ?? 'Done'),
                    onPressed: () {
                      widget.onDone!();
                      Navigator.of(context).pop();
                    },
                  ),
                );
              }
              final he = rows[i][0];
              final en = rows[i][1];
              final base = TextStyle(fontSize: _size, height: 1.6, color: Colors.white);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (he.isNotEmpty)
                      Text.rich(hebrewSpan(he, widget.highlights, base),
                          textDirection: TextDirection.rtl, textAlign: TextAlign.right),
                    if (_english && en.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(en, style: TextStyle(fontSize: _size * 0.62, height: 1.5, color: soft)),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
