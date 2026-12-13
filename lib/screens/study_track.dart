import 'package:flutter/material.dart';
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';

String subjName(int id) {
  if (id == 0) return tr('general');
  for (final s in app.SL('subjects')) {
    if (ni(s['id']) == id) return sv(s['name']);
  }
  return tr('general'); // subject was deleted, the session stays
}

double hoursOn(String day, {int? subj}) {
  var m = 0;
  for (final l in app.SL('log')) {
    if (sv(l['d']) == day && (subj == null || ni(l['subj']) == subj)) m += ni(l['min']);
  }
  return m / 60;
}

double hoursBetween(String from, String to) {
  var m = 0;
  for (final l in app.SL('log')) {
    final d = sv(l['d']);
    if (d.compareTo(from) >= 0 && d.compareTo(to) <= 0) m += ni(l['min']);
  }
  return m / 60;
}

String weekStart(DateTime d) => fmtD(d.subtract(Duration(days: d.weekday - 1)));
String fmtH(double h) => '${h.floor()}h ${((h - h.floor()) * 60).round()}m';

/// Marks, wrong answers, accuracy and percent of one mock test.
Map<String, double> mockStats(Map<String, dynamic> m) {
  final total = nd(m['total']), att = nd(m['att']), cor = nd(m['cor']);
  final mpq = nd(m['mpq']) == 0 ? 1.0 : nd(m['mpq']), neg = nd(m['neg']);
  final wrong = att > cor ? att - cor : 0.0;
  final marks = cor * mpq - wrong * neg;
  final max = total * mpq;
  return {'wrong': wrong, 'marks': marks, 'max': max, 'acc': att > 0 ? cor / att * 100 : 0, 'pct': max > 0 ? marks / max * 100 : 0};
}

// ------------------------------------------------------------------ study log
class StudyLogTab extends StatefulWidget {
  const StudyLogTab({super.key});
  @override
  State<StudyLogTab> createState() => _StudyLogTabState();
}

class _StudyLogTabState extends State<StudyLogTab> {
  final h = TextEditingController(), mi = TextEditingController();
  late final dT = TextEditingController(text: _t('daily')), wT = TextEditingController(text: _t('weekly'));
  String date = todayS();
  int subj = 0;
  int? editId;

  String _t(String k) => nd((app.study['target'] as Map)[k]) > 0 ? num2(nd((app.study['target'] as Map)[k])) : '';

  void _save() {
    final min = (int.tryParse(h.text) ?? 0) * 60 + (int.tryParse(mi.text) ?? 0);
    if (min <= 0) {
      toast(context, tr('fillAll'));
      return;
    }
    final list = app.study['log'] as List;
    final row = {'id': editId ?? DateTime.now().millisecondsSinceEpoch, 'd': date, 'subj': subj, 'min': min};
    final i = list.indexWhere((x) => (x as Map)['id'] == editId);
    if (editId != null && i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(() {
      h.clear();
      mi.clear();
      date = todayS();
      subj = 0;
      editId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tgt = app.study['target'] as Map;
    final dT_ = nd(tgt['daily']), wT_ = nd(tgt['weekly']);
    final today = hoursOn(todayS());
    final ws = weekStart(DateTime.now());
    final week = hoursBetween(ws, fmtD(parseD(ws).add(const Duration(days: 6))));
    final subjects = app.SL('subjects');
    final recent = [...app.SL('log')]..sort((a, b) => sv(b['d']).compareTo(sv(a['d'])));
    Widget bar(String label, double v, double t) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))), Text(t > 0 ? '${fmtH(v)} / ${num2(t)}h' : fmtH(v)), if (t > 0 && v >= t) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.check_circle, size: 16, color: Brand.paid))]),
            const SizedBox(height: 4),
            progressBar(t > 0 ? (v / t).clamp(0, 1).toDouble() : 0),
          ]),
        );
    return Column(children: [
      card(context, child: Column(children: [bar(tr('today'), today, dT_), bar(tr('thisWeek'), week, wT_)])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editId == null ? tr('logSession') : tr('editEntry')),
            DateField(label: tr('date'), value: date, onChanged: (v) => setState(() => date = v)),
            gap,
            DropdownButtonFormField<int>(
              isExpanded: true,
              value: subjects.any((s) => ni(s['id']) == subj) ? subj : 0,
              decoration: InputDecoration(labelText: tr('subjectL')),
              items: [DropdownMenuItem(value: 0, child: Text(tr('general'))), for (final s in subjects) DropdownMenuItem(value: ni(s['id']), child: Text(sv(s['name'])))],
              onChanged: (v) => setState(() => subj = v ?? 0),
            ),
            gap,
            row2(field(h, tr('hoursL'), type: TextInputType.number), field(mi, tr('minutesL'), type: TextInputType.number)),
            gap,
            Row(children: [
              if (editId != null) ...[OutlinedButton(onPressed: () => setState(() {
                    editId = null;
                    h.clear();
                    mi.clear();
                  }), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _save, child: Text(editId == null ? tr('add') : tr('update')))),
            ]),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('targets')),
            row2(field(dT, tr('dailyTarget'), type: numType, onChanged: (v) {
              tgt['daily'] = double.tryParse(v) ?? 0;
              app.changed();
            }), field(wT, tr('weeklyTarget'), type: numType, onChanged: (v) {
              tgt['weekly'] = double.tryParse(v) ?? 0;
              app.changed();
            })),
          ])),
      if (recent.isNotEmpty)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('recentSess')),
              for (final l in recent.take(10))
                Row(children: [
                  Expanded(child: Text('${dLabel(sv(l['d']))} · ${subjName(ni(l['subj']))}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text(fmtH(ni(l['min']) / 60)),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => setState(() {
                        editId = ni(l['id']);
                        date = sv(l['d']);
                        subj = ni(l['subj']);
                        h.text = '${ni(l['min']) ~/ 60}';
                        mi.text = '${ni(l['min']) % 60}';
                      })),
                  IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.delete_outline, size: 18, color: cs.error), onPressed: () async {
                    if (await confirmDelete(context)) {
                      (app.study['log'] as List).removeWhere((x) => identical(x, l));
                      app.changed();
                      setState(() {});
                    }
                  }),
                ]),
            ])),
    ]);
  }
}

// ------------------------------------------------------------------ subjects + syllabus
class SubjectsTab extends StatefulWidget {
  const SubjectsTab({super.key});
  @override
  State<SubjectsTab> createState() => _SubjectsTabState();
}

class _SubjectsTabState extends State<SubjectsTab> {
  final name = TextEditingController();
  final topicCtl = <int, TextEditingController>{};
  final open = <int>{};

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final subs = app.SL('subjects');
    return Column(children: [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addSubject')),
            Row(children: [
              Expanded(child: field(name, tr('subjName'))),
              const SizedBox(width: 10),
              FilledButton(onPressed: () {
                if (name.text.trim().isEmpty) {
                  toast(context, tr('fillAll'));
                  return;
                }
                subs.add({'id': app.newStudyId(), 'name': name.text.trim(), 'topics': <dynamic>[]});
                name.clear();
                app.changed();
                setState(() {});
              }, child: Text(tr('add'))),
            ]),
          ])),
      if (subs.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final s in subs) _subject(context, s, cs),
    ]);
  }

  Widget _subject(BuildContext context, Map<String, dynamic> s, ColorScheme cs) {
    final id = ni(s['id']);
    final topics = (s['topics'] as List).cast<Map<String, dynamic>>();
    final done = topics.where((t) => t['done'] == true).length;
    var mins = 0;
    for (final l in app.SL('log')) {
      if (ni(l['subj']) == id) mins += ni(l['min']);
    }
    final ctl = topicCtl.putIfAbsent(id, () => TextEditingController());
    final isOpen = open.contains(id);
    return card(context,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => setState(() => isOpen ? open.remove(id) : open.add(id)),
            child: Row(children: [
              Expanded(child: Text(sv(s['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              Text(fmtH(mins / 60), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                if (await confirmDelete(context)) {
                  app.SL('subjects').remove(s);
                  app.changed();
                  setState(() {});
                }
              }),
              Icon(isOpen ? Icons.expand_less : Icons.expand_more),
            ]),
          ),
          progressBar(topics.isEmpty ? 0 : done / topics.length),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('${tr('syllabus')}: $done / ${topics.length} ${tr('topicsDone')}${topics.isEmpty ? '' : ' (${(done / topics.length * 100).round()}%)'}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          if (isOpen) ...[
            for (final t in topics)
              Row(children: [
                Checkbox(value: t['done'] == true, onChanged: (v) {
                  t['done'] = v ?? false;
                  app.changed();
                  setState(() {});
                }),
                Expanded(child: Text(sv(t['name']), style: TextStyle(decoration: t['done'] == true ? TextDecoration.lineThrough : null))),
                IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, size: 18), onPressed: () {
                  topics.remove(t);
                  app.changed();
                  setState(() {});
                }),
              ]),
            Row(children: [
              Expanded(child: field(ctl, tr('topicName'))),
              IconButton(icon: const Icon(Icons.add_circle, color: Brand.indigo), onPressed: () {
                if (ctl.text.trim().isEmpty) return;
                topics.add({'name': ctl.text.trim(), 'done': false});
                ctl.clear();
                app.changed();
                setState(() {});
              }),
            ]),
          ],
        ]));
  }
}

// ------------------------------------------------------------------ mock tests
class MockTab extends StatefulWidget {
  const MockTab({super.key});
  @override
  State<MockTab> createState() => _MockTabState();
}

class _MockTabState extends State<MockTab> {
  final name = TextEditingController(), total = TextEditingController(), att = TextEditingController(), cor = TextEditingController(), mpq = TextEditingController(text: '1'), neg = TextEditingController(text: '0.25');
  String date = todayS();
  int subj = 0;
  int? editId;

  void _reset() {
    name.clear();
    total.clear();
    att.clear();
    cor.clear();
    mpq.text = '1';
    neg.text = '0.25';
    date = todayS();
    subj = 0;
    editId = null;
  }

  Map<String, dynamic> _row() => {'id': editId ?? DateTime.now().millisecondsSinceEpoch, 'd': date, 'name': name.text.trim(), 'subj': subj, 'total': double.tryParse(total.text) ?? 0, 'att': double.tryParse(att.text) ?? 0, 'cor': double.tryParse(cor.text) ?? 0, 'mpq': double.tryParse(mpq.text) ?? 1, 'neg': double.tryParse(neg.text) ?? 0};

  void _save() {
    final r = _row();
    if (sv(r['name']).isEmpty || nd(r['total']) <= 0 || nd(r['cor']) > nd(r['att']) || nd(r['att']) > nd(r['total'])) {
      toast(context, tr('fillAll'));
      return;
    }
    final list = app.study['mocks'] as List;
    final i = list.indexWhere((x) => (x as Map)['id'] == editId);
    if (editId != null && i >= 0) {
      list[i] = r;
    } else {
      list.add(r);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(_reset);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mocks = [...app.SL('mocks')]..sort((a, b) => sv(b['d']).compareTo(sv(a['d'])));
    final subjects = app.SL('subjects');
    final live = mockStats(_row());
    final showPreview = total.text.isNotEmpty && att.text.isNotEmpty;
    double avg = 0, best = 0;
    for (final m in mocks) {
      final p = mockStats(m)['pct']!;
      avg += p;
      if (p > best) best = p;
    }
    if (mocks.isNotEmpty) avg /= mocks.length;
    void t() => setState(() {});
    return Column(children: [
      if (mocks.isNotEmpty)
        card(context, child: Row(children: [
          Expanded(child: Column(children: [Text('${avg.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)), Text(tr('avgScore'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))])),
          Expanded(child: Column(children: [Text('${best.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.paid)), Text(tr('bestScore'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))])),
          Expanded(child: Column(children: [Text('${mocks.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)), Text(tr('tabMock'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))])),
        ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editId == null ? tr('addMock') : tr('editEntry')),
            field(name, tr('mockName')),
            gap,
            row2(DateField(label: tr('date'), value: date, onChanged: (v) => setState(() => date = v)), DropdownButtonFormField<int>(isExpanded: true, value: subjects.any((s) => ni(s['id']) == subj) ? subj : 0, decoration: InputDecoration(labelText: tr('subjectL')), items: [DropdownMenuItem(value: 0, child: Text(tr('general'))), for (final s in subjects) DropdownMenuItem(value: ni(s['id']), child: Text(sv(s['name'])))], onChanged: (v) => setState(() => subj = v ?? 0))),
            gap,
            row2(field(total, tr('totalQ'), type: TextInputType.number, onChanged: (_) => t()), field(att, tr('attemptedQ'), type: TextInputType.number, onChanged: (_) => t())),
            gap,
            row2(field(cor, tr('correctQ'), type: TextInputType.number, onChanged: (_) => t()), const SizedBox()),
            gap,
            row2(field(mpq, tr('marksCorrect'), type: numType, onChanged: (_) => t()), field(neg, tr('negMark'), type: numType, onChanged: (_) => t())),
            if (showPreview) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primaryContainer.withOpacity(.45), borderRadius: BorderRadius.circular(14)),
                child: Text('${tr('wrongL')}: ${num2(live['wrong']!)} · ${tr('marksL')}: ${num2(live['marks']!)} / ${num2(live['max']!)} (${live['pct']!.toStringAsFixed(1)}%) · ${tr('accuracyL')}: ${live['acc']!.toStringAsFixed(1)}%', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
            gap,
            Row(children: [
              if (editId != null) ...[OutlinedButton(onPressed: () => setState(_reset), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _save, child: Text(editId == null ? tr('add') : tr('update')))),
            ]),
          ])),
      for (final m in mocks)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Builder(builder: (_) {
              final s = mockStats(m);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(sv(m['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                        editId = ni(m['id']);
                        name.text = sv(m['name']);
                        date = sv(m['d']);
                        subj = ni(m['subj']);
                        total.text = num2(nd(m['total']));
                        att.text = num2(nd(m['att']));
                        cor.text = num2(nd(m['cor']));
                        mpq.text = num2(nd(m['mpq']));
                        neg.text = num2(nd(m['neg']));
                      })),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                    if (await confirmDelete(context)) {
                      (app.study['mocks'] as List).removeWhere((x) => identical(x, m));
                      app.changed();
                      setState(() {});
                    }
                  }),
                ]),
                Text('${dLabel(sv(m['d']))} · ${subjName(ni(m['subj']))}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text('${tr('marksL')}: ${num2(s['marks']!)} / ${num2(s['max']!)} (${s['pct']!.toStringAsFixed(1)}%)', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${tr('correctQ')} ${num2(nd(m['cor']))} · ${tr('wrongL')} ${num2(s['wrong']!)} · ${tr('accuracyL')} ${s['acc']!.toStringAsFixed(1)}%', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ]);
            })),
    ]);
  }
}

// ------------------------------------------------------------------ reports
class ReportTab extends StatefulWidget {
  const ReportTab({super.key});
  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  bool weekly = true;
  int offset = 0; // 0 current period, -1 previous ...

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    late DateTime from, to;
    late String label;
    if (weekly) {
      from = parseD(weekStart(DateTime.now())).add(Duration(days: 7 * offset));
      to = from.add(const Duration(days: 6));
      label = '${dLabel(fmtD(from))} - ${dLabel(fmtD(to))}';
    } else {
      final m = addM(curM(), offset);
      from = parseD('$m-01');
      to = DateTime(from.year, from.month + 1, 0);
      label = mLabel(m);
    }
    final days = to.difference(from).inDays + 1;
    final f = fmtD(from), t = fmtD(to);
    final perDay = [for (var i = 0; i < days; i++) hoursOn(fmtD(from.add(Duration(days: i))))];
    final total = perDay.fold<double>(0, (a, b) => a + b);
    final studied = perDay.where((x) => x > 0).length;
    final maxD = perDay.fold<double>(0.1, (a, b) => b > a ? b : a);
    final bySub = <int, double>{};
    for (final l in app.SL('log')) {
      final d = sv(l['d']);
      if (d.compareTo(f) >= 0 && d.compareTo(t) <= 0) bySub[ni(l['subj'])] = (bySub[ni(l['subj'])] ?? 0) + ni(l['min']) / 60;
    }
    final mocks = app.SL('mocks').where((m) => sv(m['d']).compareTo(f) >= 0 && sv(m['d']).compareTo(t) <= 0).toList();
    double mAvg = 0, aAvg = 0;
    for (final m in mocks) {
      final s = mockStats(m);
      mAvg += s['pct']!;
      aAvg += s['acc']!;
    }
    if (mocks.isNotEmpty) {
      mAvg /= mocks.length;
      aAvg /= mocks.length;
    }
    final target = nd((app.study['target'] as Map)[weekly ? 'weekly' : 'daily']) * (weekly ? 1 : days);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          ChoiceChip(label: Text(tr('weekly')), selected: weekly, onSelected: (_) => setState(() {
                weekly = true;
                offset = 0;
              })),
          const SizedBox(width: 8),
          ChoiceChip(label: Text(tr('monthly')), selected: !weekly, onSelected: (_) => setState(() {
                weekly = false;
                offset = 0;
              })),
          const Spacer(),
          IconButton(onPressed: () => setState(() => offset--), icon: const Icon(Icons.chevron_left)),
          IconButton(onPressed: offset == 0 ? null : () => setState(() => offset++), icon: const Icon(Icons.chevron_right)),
        ]),
      ),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            Text(fmtH(total), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: cs.primary)),
            kvRow(context, tr('avgPerDay'), fmtH(total / days), top: true),
            kvRow(context, tr('daysStudied'), '$studied / $days', top: true),
            if (target > 0) kvRow(context, tr('targetMet'), '${(total / target * 100).round()}%', vc: total >= target ? Brand.paid : null, top: true),
          ])),
      if (weekly || days <= 31)
        card(context,
            child: SizedBox(
              height: 100,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < days; i++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(height: 70 * perDay[i] / maxD + 1.5, margin: EdgeInsets.symmetric(horizontal: weekly ? 6 : 1), decoration: BoxDecoration(color: perDay[i] > 0 ? cs.primary : cs.outlineVariant, borderRadius: BorderRadius.circular(3))),
                      if (weekly) Padding(padding: const EdgeInsets.only(top: 4), child: Text(const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][from.add(Duration(days: i)).weekday - 1], style: const TextStyle(fontSize: 10))),
                    ]),
                  ),
              ]),
            )),
      if (bySub.isNotEmpty)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('bySubject')),
              for (final e in (bySub.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [Row(children: [Expanded(child: Text(subjName(e.key))), Text(fmtH(e.value), style: const TextStyle(fontWeight: FontWeight.w700))]), const SizedBox(height: 3), progressBar(total == 0 ? 0 : e.value / total)]),
                ),
            ])),
      if (mocks.isNotEmpty)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('mocksInPeriod')),
              kvRow(context, '${mocks.length} ${tr('tabMock')}', '${mAvg.toStringAsFixed(1)}%'),
              kvRow(context, tr('accuracyL'), '${aAvg.toStringAsFixed(1)}%', top: true),
            ])),
    ]);
  }
}
