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
  String cat = 'all';
  String status = 'all'; // all, notDone, done
  final input = TextEditingController();
  String newCat = 'room';
  String due = '';
  String newPrio = 'normal', newRep = 'none';
  static const _prios = ['high', 'normal', 'low'];
  static const cats = ['office', 'study', 'room'];

  Color catColor(String c) => c == 'office' ? Brand.up : c == 'study' ? const Color(0xFFB87700) : Brand.paid;
  IconData catIcon(String c) => c == 'office' ? Icons.business_center_rounded : c == 'study' ? Icons.menu_book_rounded : Icons.home_rounded;

  void _add() {
    final v = input.text.trim();
    if (v.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    (app.db['todos'] as List).insert(0, {'t': v, 'cat': newCat, 'done': false, 'due': due, 'prio': newPrio, 'rep': newRep});
    input.clear();
    due = '';
    newPrio = 'normal';
    newRep = 'none';
    app.changed();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = app.L('todos');
    final list = all.where((t) => (cat == 'all' || t['cat'] == cat) && (status == 'all' || (status == 'done') == (t['done'] == true))).toList()
      ..sort((a, b) {
        final d = (a['done'] == true ? 1 : 0).compareTo(b['done'] == true ? 1 : 0);
        if (d != 0) return d;
        final p = _prios.indexOf(sv(a['prio']).isEmpty ? 'normal' : sv(a['prio'])).compareTo(_prios.indexOf(sv(b['prio']).isEmpty ? 'normal' : sv(b['prio'])));
        if (p != 0) return p;
        return (sv(a['due']).isEmpty ? '9999' : sv(a['due'])).compareTo(sv(b['due']).isEmpty ? '9999' : sv(b['due']));
      });
    final doneN = all.where((t) => t['done'] == true).length;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('todo'), sub: '$doneN / ${all.length} ${tr('ofDone')}'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: all.isEmpty ? const SizedBox() : ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: doneN / all.length, minHeight: 8)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in const ['all', 'notDone', 'done']) ChoiceChip(label: Text(s == 'all' ? tr('all') : tr(s)), selected: status == s, onSelected: (_) => setState(() => status = s)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final k in ['all', ...cats]) FilterChip(label: Text(tr(k)), selected: cat == k, onSelected: (_) => setState(() => cat = k)),
        ]),
      ),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('allClear'), style: TextStyle(color: cs.onSurfaceVariant)))),
      for (final t in list) _taskCard(context, t),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('newTask')),
            field(input, tr('newTask')),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [for (final k in cats) ChoiceChip(avatar: Icon(catIcon(k), size: 16), label: Text(tr(k)), selected: newCat == k, onSelected: (_) => setState(() => newCat = k))]),
            const SizedBox(height: 10),
            DateField(label: tr('dueOpt'), value: due, onChanged: (v) => setState(() => due = v)),
            const SizedBox(height: 10),
            Text(tr('priority'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [for (final p in _prios) ChoiceChip(label: Text(tr('prio_$p')), selected: newPrio == p, onSelected: (_) => setState(() => newPrio = p))]),
            const SizedBox(height: 10),
            Text(tr('repeatL'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, children: [for (final r in const ['none', 'daily', 'weekly', 'monthly']) ChoiceChip(label: Text(tr('rep_$r')), selected: newRep == r, onSelected: (_) => setState(() => newRep = r))]),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _add, child: Text(tr('add')))),
          ])),
    ]);
  }

  /// Completing a repeating task creates the next one once (never twice, even if toggled back and forth).
  void _spawnNext(Map<String, dynamic> t) {
    final rep = sv(t['rep']);
    if (t['done'] != true || rep.isEmpty || rep == 'none' || t['spawned'] == true) return;
    final base = parseD(sv(t['due']).isEmpty ? todayS() : sv(t['due']));
    final next = rep == 'daily' ? base.add(const Duration(days: 1)) : rep == 'weekly' ? base.add(const Duration(days: 7)) : addMonthsClamped(base, 1);
    t['spawned'] = true;
    (app.db['todos'] as List).insert(0, {'t': sv(t['t']), 'cat': t['cat'], 'done': false, 'due': fmtD(next), 'prio': t['prio'] ?? 'normal', 'rep': rep});
  }

  Widget _taskCard(BuildContext context, Map<String, dynamic> t) {
    final cs = Theme.of(context).colorScheme;
    final done = t['done'] == true;
    final c = catColor(sv(t['cat']));
    final dueS = sv(t['due']);
    final overdue = dueS.isNotEmpty && !done && dleft(dueS) < 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: done ? Brand.paid.withOpacity(.4) : cs.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: c.withOpacity(.14), borderRadius: BorderRadius.circular(11)), child: Icon(catIcon(sv(t['cat'])), size: 19, color: c)),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sv(t['t']), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, decoration: done ? TextDecoration.lineThrough : null, color: done ? cs.onSurfaceVariant : null)),
                const SizedBox(height: 4),
                Wrap(spacing: 8, children: [
                  Text(tr(sv(t['cat'])), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c)),
                  if (sv(t['prio']) == 'high') Text(tr('prio_high'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Brand.miss)),
                  if (sv(t['rep']).isNotEmpty && sv(t['rep']) != 'none') Text('↻ ${tr('rep_${sv(t['rep'])}')}', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  if (dueS.isNotEmpty) Text('${tr('dueDate')} ${dLabel(dueS)}', style: TextStyle(fontSize: 11.5, color: overdue ? Brand.miss : cs.onSurfaceVariant, fontWeight: overdue ? FontWeight.w700 : FontWeight.w400)),
                ]),
              ]),
            ),
          ),
          IconButton(
              icon: Icon(Icons.delete_outline, size: 21, color: cs.onSurfaceVariant),
              onPressed: () async {
                if (await confirmDelete(context)) {
                  (app.db['todos'] as List).removeWhere((x) => identical(x, t));
                  app.changed();
                  setState(() {});
                }
              }),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: false, label: Text(tr('notDone')), icon: const Icon(Icons.radio_button_unchecked, size: 16)),
              ButtonSegment(value: true, label: Text(tr('done')), icon: const Icon(Icons.check_circle_rounded, size: 16)),
            ],
            selected: {done},
            onSelectionChanged: (s) {
              t['done'] = s.first;
              _spawnNext(t);
              app.changed();
              setState(() {});
            },
          ),
        ),
      ]),
    );
  }
}
