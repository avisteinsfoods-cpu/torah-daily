import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// Shows any Sefaria text (siddur section, tehillim, parsha...).
class ReaderScreen extends StatefulWidget {
  final String title;
  final String ref;
  final bool showEnglish;
  const ReaderScreen({super.key, required this.title, required this.ref, required this.showEnglish});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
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
            icon: Icon(_english ? Icons.translate : Icons.translate_outlined,
                color: _english ? gold : soft),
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
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final he = rows[i][0];
              final en = rows[i][1];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (he.isNotEmpty)
                      Text(he,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: _size, height: 1.6, color: Colors.white)),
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
