import 'package:flutter/material.dart';
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});
  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  String tab = studyTab.value;
  final hrs = TextEditingController();
  final subj = TextEditingController();
  final strat = TextEditingController(text: sv(app.study['strategy']));
  final newPlan = TextEditingController();
  final chS = TextEditingController();
  final chC = TextEditingController();
  String chP = 'high';
  final vN = TextEditingController();
  final vF = TextEditingController();
  String vL = '';

  void _save() {
    app.changed();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ex = app.SL('ex');
    final given = ex.where((e) => e['state'] == 'given').length;
    final pend = ex.where((e) => e['state'] == 'up').length;
    final stats = [
      [inr(app.studySpent), 'spent'],
      ['${ex.length}', 'applied'],
      ['$given', 'given'],
      ['$pend', 'pending']
    ];
    const tabs = [['hours', 'tHours'], ['plan', 'tPlan'], ['chap', 'tChap'], ['vac', 'tVac'], ['exams', 'tExam']];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('study'), sub: tr('studySub')),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Row(children: [
          for (final s in stats)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                child: Column(children: [Text(s[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), Text(tr(s[1]), style: TextStyle(fontSize: 10.5, color: Theme.of(context).colorScheme.onSurfaceVariant))]),
              ),
            ),
        ]),
      ),
      card(context, child: Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tabs) ChoiceChip(label: Text(tr(t[1])), selected: tab == t[0], onSelected: (_) => setState(() => tab = t[0]))])),
      if (tab == 'hours') ..._hours(context),
      if (tab == 'plan') ..._plan(context),
      if (tab == 'chap') ..._chapters(context),
      if (tab == 'vac') ..._vacancies(context),
      if (tab == 'exams') ..._exams(context),
    ]);
  }

  // ---- hours ----
  List<Widget> _hours(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hours = app.study['hours'] as Map<String, dynamic>;
    final days = [for (var i = 6; i >= 0; i--) fmtD(today0().subtract(Duration(days: i)))];
    final vals = [for (final d in days) nd(hours[d])];
    double mx = 1, total = 0;
    for (final v in vals) {
      if (v > mx) mx = v;
      total += v;
    }
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle('${tr('week')} · ${num2(total)} h'),
            SizedBox(
              height: 110,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text(vals[i] == 0 ? '' : num2(vals[i]), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        Container(height: 3 + 70 * vals[i] / mx, decoration: BoxDecoration(color: days[i] == todayS() ? Brand.gold : cs.primary, borderRadius: BorderRadius.circular(6))),
                        const SizedBox(height: 4),
                        Text(wd[parseD(days[i]).weekday - 1], style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('logHours')),
            row2(field(hrs, tr('hoursL'), type: numType), field(subj, tr('subjectL'))),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              final h = double.tryParse(hrs.text) ?? 0;
              if (h <= 0) {
                toast(context, tr('fillAll'));
                return;
              }
              hours[todayS()] = nd(hours[todayS()]) + h;
              hrs.clear();
              subj.clear();
              _save();
              toast(context, tr('saved'));
            }, child: Text(tr('add')))),
          ])),
    ];
  }

  // ---- strategy planner ----
  List<Widget> _plan(BuildContext context) {
    final plan = app.SL('plan');
    return [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('strategy')),
            field(strat, tr('strategy'), lines: 4, onChanged: (v) {
              app.study['strategy'] = v;
              app.changed();
            }),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('dailyPlan')),
            for (final p in plan)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () {
                  p['done'] = p['done'] != true;
                  _save();
                },
                leading: Icon(p['done'] == true ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: p['done'] == true ? Brand.paid : null),
                title: Text(sv(p['t']), style: TextStyle(decoration: p['done'] == true ? TextDecoration.lineThrough : null)),
                trailing: IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                  (app.study['plan'] as List).remove(p);
                  _save();
                }),
              ),
            Row(children: [
              Expanded(child: field(newPlan, tr('newPlan'))),
              const SizedBox(width: 8),
              FilledButton(onPressed: () {
                if (newPlan.text.trim().isEmpty) return;
                (app.study['plan'] as List).add({'t': newPlan.text.trim(), 'done': false});
                newPlan.clear();
                _save();
              }, child: Text(tr('add'))),
            ]),
          ])),
    ];
  }

  // ---- important chapters ----
  List<Widget> _chapters(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ch = app.SL('chap');
    return [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('impChap')),
            if (ch.isEmpty) Text(tr('nothing')),
            for (final c in ch)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () {
                  c['done'] = c['done'] != true;
                  _save();
                },
                leading: Icon(c['done'] == true ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: c['done'] == true ? Brand.paid : null),
                title: Text(sv(c['c']), style: TextStyle(decoration: c['done'] == true ? TextDecoration.lineThrough : null)),
                subtitle: Text(sv(c['s']), style: TextStyle(color: cs.onSurfaceVariant)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr(c['p'] == 'high' ? 'high' : 'med'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c['p'] == 'high' ? Brand.miss : cs.onSurfaceVariant)),
                  IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                    (app.study['chap'] as List).remove(c);
                    _save();
                  }),
                ]),
              ),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            row2(field(chS, tr('subjectL')), field(chC, tr('chapter'))),
            gap,
            DropdownButtonFormField<String>(value: chP, decoration: InputDecoration(labelText: tr('priority')), items: [DropdownMenuItem(value: 'high', child: Text(tr('high'))), DropdownMenuItem(value: 'med', child: Text(tr('med')))], onChanged: (v) => setState(() => chP = v ?? 'high')),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              if (chC.text.trim().isEmpty) {
                toast(context, tr('fillAll'));
                return;
              }
              (app.study['chap'] as List).add({'s': chS.text.trim().isEmpty ? '-' : chS.text.trim(), 'c': chC.text.trim(), 'p': chP, 'done': false});
              chS.clear();
              chC.clear();
              _save();
            }, child: Text(tr('add')))),
          ])),
    ];
  }

  // ---- vacancies ----
  List<Widget> _vacancies(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final vac = app.SL('vac');
    final ex = app.SL('ex');
    return [
      sectionRow(context, tr('openVac')),
      if (vac.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final v in vac)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(sv(v['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                tagChip(v['filled'] == true && v['paid'] == true ? tr('paid') : v['filled'] == true ? tr('homeFee') : tr('homeFill'), v['filled'] == true && v['paid'] == true ? 'paid' : 'gold'),
                IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                  (app.study['vac'] as List).remove(v);
                  _save();
                }),
              ]),
              kvRow(context, tr('lastDate'), '${dLabel(sv(v['last']))} · ${dleft(sv(v['last']))} ${tr('daysLeft')}'),
              kvRow(context, tr('fee'), inr(nd(v['fee'])), top: true),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                FilterChip(label: Text('${tr('formFilled')}: ${tr(v['filled'] == true ? 'yes' : 'no')}'), selected: v['filled'] == true, onSelected: (_) {
                  v['filled'] = v['filled'] != true;
                  if (v['filled'] != true) v['paid'] = false;
                  _save();
                }),
                if (v['filled'] == true)
                  FilterChip(label: Text('${tr('feePaid')}: ${tr(v['paid'] == true ? 'yes' : 'no')}'), selected: v['paid'] == true, onSelected: (_) {
                    v['paid'] = v['paid'] != true;
                    _save();
                  }),
              ]),
              if (v['filled'] == true && v['paid'] == true) ...[
                gap,
                SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
                  (app.study['vac'] as List).remove(v);
                  (app.study['ex'] as List).add({'id': app.newStudyId(), 'name': v['name'], 'fee': v['fee'], 'date': sv(v['exam']), 'state': 'up', 'res': ''});
                  _save();
                  toast(context, tr('saved'));
                }, child: Text(tr('complete')))),
                Text(tr('completeHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ] else ...[
                gap,
                DateField(label: tr('reminder'), value: sv(v['rem']), onChanged: (d) {
                  v['rem'] = d;
                  _save();
                  toast(context, tr('reminderSet'));
                }),
              ],
            ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('newVac')),
            field(vN, tr('vacName')),
            gap,
            row2(DateField(label: tr('lastDate'), value: vL, onChanged: (d) => setState(() => vL = d)), field(vF, tr('fee'), type: numType)),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              if (vN.text.trim().isEmpty || vL.isEmpty) {
                toast(context, tr('fillAll'));
                return;
              }
              final rem = fmtD(parseD(vL).subtract(const Duration(days: 2)));
              (app.study['vac'] as List).add({'id': app.newStudyId(), 'name': vN.text.trim(), 'last': vL, 'fee': double.tryParse(vF.text) ?? 0, 'filled': false, 'paid': false, 'rem': rem, 'exam': ''});
              vN.clear();
              vF.clear();
              vL = '';
              _save();
            }, child: Text(tr('add')))),
          ])),
      sectionRow(context, tr('filledForms')),
      card(context, child: ex.isEmpty ? Text(tr('nothing')) : Column(children: [for (var i = 0; i < ex.length; i++) kvRow(context, sv(ex[i]['name']), inr(nd(ex[i]['fee'])), top: i > 0)])),
    ];
  }

  // ---- exams ----
  List<Widget> _exams(BuildContext context) {
    final ex = app.SL('ex');
    final up = ex.where((e) => e['state'] == 'up').toList()..sort((a, b) => (sv(a['date']).isEmpty ? '9' : sv(a['date'])).compareTo(sv(b['date']).isEmpty ? '9' : sv(b['date'])));
    final dn = ex.where((e) => e['state'] == 'given').toList();
    return [
      sectionRow(context, tr('upExams')),
      if (up.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final e in up)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(sv(e['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                tagChip(sv(e['date']).isEmpty ? tr('dateNotLive') : dleft(sv(e['date'])) > 0 ? '${dleft(sv(e['date']))} ${tr('daysLeft')}' : dleft(sv(e['date'])) == 0 ? tr('today') : tr('passed'), sv(e['date']).isEmpty ? 'gold' : 'upcoming'),
              ]),
              gap,
              DateField(label: sv(e['date']).isEmpty ? tr('setDate') : tr('examTag'), value: sv(e['date']), onChanged: (d) {
                e['date'] = d;
                _save();
              }),
              kvRow(context, tr('fee'), inr(nd(e['fee']))),
              SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () {
                e['state'] = 'given';
                e['res'] = 'awaited';
                if (sv(e['date']).isEmpty) e['date'] = todayS();
                _save();
              }, child: Text(tr('appeared')))),
            ])),
      sectionRow(context, tr('doneExams')),
      card(context,
          child: dn.isEmpty
              ? Text(tr('nothing'))
              : Column(children: [
                  for (final e in dn)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Expanded(child: Text(sv(e['name']), style: const TextStyle(fontWeight: FontWeight.w700))), Text(inr(nd(e['fee'])))]),
                        Text(dLabel(sv(e['date'])), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: sv(e['res']).isEmpty ? 'awaited' : sv(e['res']),
                          decoration: InputDecoration(labelText: tr('result')),
                          items: [for (final r in const ['awaited', 'qualified', 'notQ']) DropdownMenuItem(value: r, child: Text(tr(r)))],
                          onChanged: (v) {
                            e['res'] = v ?? 'awaited';
                            app.changed();
                          },
                        ),
                      ]),
                    ),
                ])),
    ];
  }
}
