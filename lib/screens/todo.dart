import 'package:flutter/material.dart';
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';

class TodoScreen extends StatefulWidget {
  const TodoScreen({super.key});
  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  String filt = 'all';
  final input = TextEditingController();
  static const cats = ['office', 'study', 'room'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = app.L('todos');
    final list = all.where((t) => filt == 'all' || t['cat'] == filt).toList()..sort((a, b) => ((a['done'] == true) ? 1 : 0).compareTo((b['done'] == true) ? 1 : 0));
    final done = all.where((t) => t['done'] == true).length;
    Color catColor(String c) => c == 'office' ? Brand.up : c == 'study' ? Brand.gold : Brand.paid;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('todo'), sub: '$done / ${all.length} ${tr('ofDone')}'),
      card(context,
          child: Column(children: [
            Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, children: [for (final k in ['all', ...cats]) ChoiceChip(label: Text(tr(k)), selected: filt == k, onSelected: (_) => setState(() => filt = k))])),
            if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('allClear'))),
            for (final t in list)
              Dismissible(
                key: ObjectKey(t),
                direction: DismissDirection.endToStart,
                background: Container(color: Brand.miss, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
                onDismissed: (_) {
                  (app.db['todos'] as List).removeWhere((x) => identical(x, t));
                  app.changed();
                  setState(() {});
                },
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () {
                    t['done'] = t['done'] != true;
                    app.changed();
                    setState(() {});
                  },
                  leading: Icon(t['done'] == true ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: t['done'] == true ? Brand.paid : cs.onSurfaceVariant),
                  title: Text(sv(t['t']), style: TextStyle(decoration: t['done'] == true ? TextDecoration.lineThrough : null, color: t['done'] == true ? cs.onSurfaceVariant : null)),
                  trailing: Text(tr(sv(t['cat'])), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: catColor(sv(t['cat'])))),
                ),
              ),
          ])),
      card(context,
          child: Row(children: [
            Expanded(child: field(input, tr('newTask'))),
            const SizedBox(width: 8),
            FilledButton(onPressed: () {
              final v = input.text.trim();
              if (v.isEmpty) return;
              (app.db['todos'] as List).insert(0, {'t': v, 'cat': filt == 'all' ? 'room' : filt, 'done': false});
              input.clear();
              app.changed();
              setState(() {});
            }, child: Text(tr('add'))),
          ])),
    ]);
  }
}
