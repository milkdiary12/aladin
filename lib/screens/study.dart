import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../i18n.dart';
import '../sarkari.dart';
import '../ui.dart';
import 'study_track.dart';

const _quals = ['q10', 'q12', 'qDip', 'qUG', 'qGrad', 'qMaster', 'qPM'];
const _common = ['arts', 'commerce', 'science', 'engg', 'cs', 'law', 'edu', 'agri', 'mgmt', 'medical', 'other'];
const _streamOpts = {
  'q12': ['science', 'commerce', 'arts'],
  'qDip': ['civil', 'mech', 'elec', 'electronics', 'cs', 'other'],
  'qUG': _common,
  'qGrad': _common,
  'qMaster': _common,
  'qPM': _common,
};

Map<String, dynamic> _streamMap() => app.study['streams'] as Map<String, dynamic>;
Set<String> _myStreams() => {for (final l in _streamMap().values) for (final x in (l as List)) if (x != 'other') x.toString()};

/// Opens a link only if it is on the allowed site.
Future<void> openSafe(BuildContext c, String url) async {
  if (!isAllowedUrl(url)) {
    toast(c, tr('badFile'));
    return;
  }
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

bool isApplied(Map<String, dynamic> v) => v['filled'] == true && v['paid'] == true;

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});
  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  String tab = const {'exams', 'vac', 'log', 'subj', 'mock', 'rep'}.contains(studyTab.value) ? studyTab.value : 'log';
  bool busy = false;
  String msg = '';
  final vN = TextEditingController();
  final vF = TextEditingController();
  String vL = '';

  @override
  void initState() {
    super.initState();
    // Quietly look for updates on approved vacancies when the screen opens (at most every 3 hours).
    final lc = sv(app.study['lastCheck']);
    final stale = lc.isEmpty || DateTime.tryParse(lc.replaceFirst(' ', 'T'))?.isBefore(DateTime.now().subtract(const Duration(hours: 3))) != false;
    if (stale && app.SL('vac').isNotEmpty) _updates(silent: true);
  }

  void _save() {
    app.changed();
    if (mounted) setState(() {});
  }

  Future<void> _find() async {
    final lvl = userLevel(app.study['qual'] as List);
    if (lvl == 0) {
      toast(context, tr('qualHelp'));
      return;
    }
    setState(() {
      busy = true;
      msg = tr('fetching');
    });
    try {
      final skip = <String>{
        for (final r in app.study['rejected'] as List) r.toString(),
        for (final v in app.SL('vac')) sv(v['url']),
        for (final p in app.SL('pending')) sv(p['url']),
      };
      final found = await fetchVacancies(skip);
      final pend = app.study['pending'] as List;
      final mine = _myStreams();
      var n = 0;
      for (final f in found) {
        if (f.level != 0 && f.level > lvl) continue;
        // Stream only matters for diploma and above posts.
        if (f.level >= 3 && !streamFits(f.streams, mine)) continue;
        pend.add({'title': f.title, 'url': f.url, 'last': f.last, 'level': f.level, 'streams': f.streams.toList()});
        n++;
      }
      app.study['lastCheck'] = nowStamp();
      app.changed();
      msg = n == 0 ? tr('noneNew') : '$n ${tr('newFound')}';
    } catch (_) {
      msg = tr('fetchFail');
    }
    if (mounted) setState(() => busy = false);
    await _updates(silent: true);
  }

  Future<void> _updates({bool silent = false}) async {
    final vacs = app.SL('vac').where((v) => sv(v['url']).isNotEmpty).toList();
    if (vacs.isEmpty) return;
    if (!silent && mounted) setState(() => busy = true);
    try {
      final hits = await fetchUpdates({for (final v in vacs) '${v['id']}': sv(v['name'])});
      for (final v in vacs) {
        final list = (v['updates'] as List?) ?? [];
        v['updates'] = list;
        for (final h in hits['${v['id']}'] ?? <UpdateHit>[]) {
          if (list.any((u) => (u as Map)['url'] == h.url)) continue;
          list.add({'type': h.type, 'title': h.title, 'url': h.url, 'seen': false});
        }
      }
      app.study['lastCheck'] = nowStamp();
      app.changed();
    } catch (_) {
      if (!silent && mounted) toast(context, tr('fetchFail'));
    }
    if (mounted) setState(() => busy = false);
  }

  void _approve(Map<String, dynamic> p) {
    (app.study['pending'] as List).remove(p);
    app.SL('vac').add({
      'id': app.newStudyId(),
      'name': sv(p['title']),
      'url': sv(p['url']),
      'last': sv(p['last']),
      'fee': 0,
      'filled': false,
      'paid': false,
      'examDate': '',
      'correction': '',
      'appeared': false,
      'res': '',
      'updates': <dynamic>[],
    });
    _save();
    _updates(silent: true);
  }

  void _reject(Map<String, dynamic> p) {
    (app.study['rejected'] as List).add(sv(p['url']));
    (app.study['pending'] as List).remove(p);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final vacs = app.SL('vac');
    final applied = vacs.where(isApplied).toList();
    final stats = [
      [inr(app.studySpent), 'spent'],
      ['${vacs.length - applied.length}', 'tVac'],
      ['${applied.length}', 'examInfo'],
      ['${applied.where((v) => v['appeared'] == true).length}', 'appeared'],
    ];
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
                decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: cs.outlineVariant)),
                child: Column(children: [Text(s[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), Text(tr(s[1]), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant))]),
              ),
            ),
        ]),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(children: [
          for (final t in const [['log', 'tabLog'], ['subj', 'tabSubj'], ['mock', 'tabMock'], ['rep', 'tabRep'], ['vac', 'vacancies'], ['exams', 'examInfo']])
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(tr(t[1])), selected: tab == t[0], onSelected: (_) => setState(() => tab = t[0]))),
        ]),
      ),
      if (tab == 'log') const StudyLogTab(),
      if (tab == 'subj') const SubjectsTab(),
      if (tab == 'mock') const MockTab(),
      if (tab == 'rep') const ReportTab(),
      if (tab == 'vac') ..._vacTab(context, cs),
      if (tab == 'exams') ..._examTab(context, cs),
    ]);
  }

  // ------------------------------------------------------------ vacancies
  List<Widget> _vacTab(BuildContext context, ColorScheme cs) {
    final qual = (app.study['qual'] as List).cast<dynamic>();
    final pend = app.SL('pending');
    final tracked = app.SL('vac').where((v) => !isApplied(v)).toList()..sort((a, b) => (sv(a['last']).isEmpty ? '9999' : sv(a['last'])).compareTo(sv(b['last']).isEmpty ? '9999' : sv(b['last'])));
    return [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('qualification')),
            Text(tr('qualHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final q in _quals)
                FilterChip(
                    label: Text(tr(q)),
                    selected: qual.contains(q),
                    onSelected: (v) {
                      if (v) {
                        qual.add(q);
                      } else {
                        qual.remove(q);
                        _streamMap().remove(q);
                      }
                      _save();
                    }),
            ]),
            for (final q in _quals.where((q) => qual.contains(q) && _streamOpts.containsKey(q))) ...[
              const SizedBox(height: 10),
              Text('${tr('streamFor')} ${tr(q)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final st in _streamOpts[q]!)
                  FilterChip(
                      label: Text(tr('st_$st')),
                      selected: ((_streamMap()[q] as List?) ?? []).contains(st),
                      onSelected: (v) {
                        final l = (_streamMap()[q] as List?)?.toList() ?? <dynamic>[];
                        v ? l.add(st) : l.remove(st);
                        _streamMap()[q] = l;
                        _save();
                      }),
              ]),
            ],
            if (qual.any(_streamOpts.containsKey)) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr('streamHelp'), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant))),
            gap,
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                  onPressed: busy ? null : _find,
                  icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.travel_explore),
                  label: Text(tr('findNew'))),
            ),
            if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600))),
            const SizedBox(height: 4),
            Text('${tr('secureNote')}${sv(app.study['lastCheck']).isEmpty ? '' : '\n${tr('lastChecked')}: ${sv(app.study['lastCheck'])}'}', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ])),
      if (pend.isNotEmpty) sectionRow(context, '${tr('pending')} (${pend.length})'),
      for (final p in pend)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sv(p['title']), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (sv(p['last']).isNotEmpty) tagChip('${tr('lastDateL')} ${dLabel(sv(p['last']))}', 'upcoming'),
                if (ni(p['level']) == 0) tagChip(tr('unknownElig'), 'gold'),
                for (final st in ((p['streams'] as List?) ?? []).take(3)) tagChip(tr('st_$st'), 'upcoming'),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: Brand.paid), onPressed: () => _approve(p), child: Text(tr('approve')))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => _reject(p), child: Text(tr('reject')))),
                IconButton(icon: const Icon(Icons.open_in_new, size: 20), tooltip: tr('openSite'), onPressed: () => openSafe(context, sv(p['url']))),
              ]),
            ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Row(children: [
          Expanded(child: Text(tr('tracked'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          TextButton.icon(onPressed: busy ? null : () => _updates(), icon: const Icon(Icons.refresh, size: 18), label: Text(tr('checkUpd'))),
        ]),
      ),
      if (tracked.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final v in tracked) _vacCard(context, v, cs),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addVac')),
            field(vN, tr('vacName')),
            gap,
            row2(DateField(label: tr('lastDateL'), value: vL, onChanged: (v) => setState(() => vL = v)), field(vF, tr('feeL'), type: numType)),
            gap,
            SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                    onPressed: () {
                      if (vN.text.trim().isEmpty) {
                        toast(context, tr('fillAll'));
                        return;
                      }
                      app.SL('vac').add({'id': app.newStudyId(), 'name': vN.text.trim(), 'url': '', 'last': vL, 'fee': double.tryParse(vF.text) ?? 0, 'filled': false, 'paid': false, 'examDate': '', 'correction': '', 'appeared': false, 'res': '', 'updates': <dynamic>[]});
                      vN.clear();
                      vF.clear();
                      vL = '';
                      _save();
                    },
                    child: Text(tr('add')))),
          ])),
    ];
  }

  Widget _updateChips(BuildContext context, Map<String, dynamic> v) {
    final ups = ((v['updates'] as List?) ?? []).cast<Map>();
    if (ups.isEmpty) return Text(tr('noUpd'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant));
    const names = {'admit': 'Admit card', 'result': 'Result', 'key': 'Answer key', 'corr': 'Correction'};
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final u in ups)
        ActionChip(
          avatar: u['seen'] == true ? null : const Icon(Icons.fiber_new, size: 18, color: Brand.miss),
          label: Text(names[u['type']] ?? '${u['type']}'),
          onPressed: () {
            u['seen'] = true;
            app.changed();
            setState(() {});
            openSafe(context, sv(u['url']));
          },
        ),
    ]);
  }

  Widget _vacCard(BuildContext context, Map<String, dynamic> v, ColorScheme cs) {
    final last = sv(v['last']);
    final left = last.isEmpty ? null : dleft(last);
    final fee = TextEditingController(text: nd(v['fee']) > 0 ? num2(nd(v['fee'])) : '');
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(sv(v['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
            if (sv(v['url']).isNotEmpty) IconButton(icon: const Icon(Icons.open_in_new, size: 20), onPressed: () => openSafe(context, sv(v['url']))),
            IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
              if (await confirmDelete(context)) {
                app.SL('vac').remove(v);
                _save();
              }
            }),
          ]),
          if (left != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: tagChip(left < 0 ? tr('overdue') : '${tr('lastDateL')} ${dLabel(last)} · $left ${tr('days')}', left < 0 ? 'missed' : left <= 5 ? 'gold' : 'upcoming'),
            ),
          SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(tr('appFilled')), value: v['filled'] == true, onChanged: (x) {
            v['filled'] = x;
            if (!x) v['paid'] = false;
            _save();
          }),
          if (v['filled'] == true) ...[
            Row(children: [
              Expanded(child: field(fee, tr('feeL'), type: numType, onChanged: (x) {
                v['fee'] = double.tryParse(x) ?? 0;
                app.changed();
              })),
              const SizedBox(width: 10),
              Expanded(child: SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(tr('feePaid')), value: v['paid'] == true, onChanged: (x) {
                v['paid'] = x;
                _save();
              })),
            ]),
            if (v['paid'] != true) Padding(padding: const EdgeInsets.only(top: 2), child: Text(tr('applyPending'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          ],
          gap,
          row2(DateField(label: tr('lastDateL'), value: last, onChanged: (x) {
            v['last'] = x;
            _save();
          }), DateField(label: tr('corrDate'), value: sv(v['correction']), onChanged: (x) {
            v['correction'] = x;
            _save();
          })),
          gap,
          DateField(label: tr('examDateL'), value: sv(v['examDate']), onChanged: (x) {
            v['examDate'] = x;
            _save();
          }),
          gap,
          _updateChips(context, v),
        ]));
  }

  // ------------------------------------------------------------ exam info
  List<Widget> _examTab(BuildContext context, ColorScheme cs) {
    final list = app.SL('vac').where(isApplied).toList()
      ..sort((a, b) => (sv(a['examDate']).isEmpty ? '9999' : sv(a['examDate'])).compareTo(sv(b['examDate']).isEmpty ? '9999' : sv(b['examDate'])));
    return [
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('applyPending'), textAlign: TextAlign.center))),
      for (final v in list) _examCard(context, v, cs),
    ];
  }

  Widget _examCard(BuildContext context, Map<String, dynamic> v, ColorScheme cs) {
    final d = sv(v['examDate']);
    final left = d.isEmpty ? null : dleft(d);
    final res = TextEditingController(text: sv(v['res']));
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(sv(v['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
            if (sv(v['url']).isNotEmpty) IconButton(icon: const Icon(Icons.open_in_new, size: 20), onPressed: () => openSafe(context, sv(v['url']))),
          ]),
          Wrap(spacing: 6, children: [
            tagChip(d.isEmpty ? tr('dateNotLive') : left! < 0 ? dLabel(d) : '${dLabel(d)} · $left ${tr('daysLeft')}', d.isEmpty ? 'gold' : left! < 0 ? 'paid' : 'upcoming'),
            if (nd(v['fee']) > 0) tagChip('${tr('feePaid')} ${inr(nd(v['fee']))}', 'paid'),
          ]),
          if (sv(v['correction']).isNotEmpty) kvRow(context, tr('corrDate'), dLabel(sv(v['correction'])), top: true),
          gap,
          DateField(label: tr('examDateL'), value: d, onChanged: (x) {
            v['examDate'] = x;
            _save();
          }),
          SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(tr('appeared')), value: v['appeared'] == true, onChanged: (x) {
            v['appeared'] = x;
            _save();
          }),
          field(res, tr('resultL'), onChanged: (x) {
            v['res'] = x;
            app.changed();
          }),
          gap,
          _updateChips(context, v),
          TextButton(onPressed: () {
            v['filled'] = false;
            v['paid'] = false;
            _save();
          }, child: Text(tr('notDone'))),
        ]));
  }
}
