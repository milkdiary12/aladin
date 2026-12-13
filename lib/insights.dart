import 'data.dart';
import 'i18n.dart';
import 'screens/study_track.dart';
import 'screens/loans.dart';

/// One reminder. `key` is unique per event, so the same event is never listed twice.
class Rem {
  final String key, kind, title, sub, date;
  final int nav;
  final bool actionable; // has its own buttons on Home (EMI prompts, household items, cylinder)
  Rem(this.key, this.kind, this.date, this.title, this.sub, this.nav, {this.actionable = false});
  bool get isLate => date.isNotEmpty && dleft(date) < 0;
}

String _p2(int n) => n.toString().padLeft(2, '0');

/// All reminders built from the real records. Nothing is stored, so nothing can get out of sync.
List<Rem> buildReminders() {
  final out = <Rem>[];
  final seen = <String>{};
  void add(Rem r) {
    if (seen.add(r.key)) out.add(r);
  }

  final today = todayS();
  final cm = curM();
  final dimDay = DateTime(DateTime.now().year, DateTime.now().month + 1, 0).day;

  // bills
  for (final b in app.homeBills()) {
    if (b.status == 'paid') continue;
    if (b.nav == 2) {
      final dd = ni(app.hhInfo['rentDue']) <= 0 ? 5 : ni(app.hhInfo['rentDue']);
      add(Rem('bill:rent:$cm', 'bill', '$cm-${_p2(dd.clamp(1, dimDay))}', b.title, '${inr(b.amt)} · ${tr(b.status)}', 2));
    } else if (b.nav == 3) {
      final dd = ni(app.hhInfo['elecDue']) <= 0 ? 15 : ni(app.hhInfo['elecDue']);
      add(Rem('bill:bijli:$cm', 'bill', '$cm-${_p2(dd.clamp(1, dimDay))}', b.title, '${inr(b.amt)} · ${tr(b.status)}', 3));
    } else if (b.nav == 1) {
      add(Rem('bill:milk:$cm', 'bill', '$cm-${_p2(dimDay)}', b.title, '${inr(b.amt)} · ${tr(b.status)}', 1));
    }
  }
  // loans and credit lines
  for (final l in app.activeLoans) {
    for (final i in promptIdx(l)) {
      add(Rem('emi:${l['id']}:$i', 'emi', instDate(l, i), '${sv(l['name'])} · ${inr(instAmt(l, i))}', instLabel(instStatus(l, i)), 5, actionable: true));
    }
    for (var i = 0; i < instCount(l); i++) {
      final s = marksOf(l)['$i'];
      if (s == 'paid' || s == 'lapsed') continue;
      final d = dleft(instDate(l, i));
      if (d > 0 && d <= 3) add(Rem('emisoon:${l['id']}:$i', 'emiSoon', instDate(l, i), '${sv(l['name'])} · ${inr(instAmt(l, i))}', '${tr('due')} ${dLabel(instDate(l, i))}', 5));
      break;
    }
  }
  // tasks
  for (final t in app.L('todos')) {
    final d = sv(t['due']);
    if (t['done'] == true || d.isEmpty || dleft(d) > 2) continue;
    add(Rem('task:${sv(t['t'])}:$d', 'task', d, sv(t['t']), tr(sv(t['cat'])), 6));
  }
  // study
  final tgt = nd((app.study['target'] as Map)['daily']);
  if (tgt > 0 && hoursOn(today) < tgt) add(Rem('study:$today', 'study', today, '${tr('dailyTarget').replaceAll(RegExp(r' \(.*\)'), '')}: ${fmtH(hoursOn(today))} / ${num2(tgt)}h', tr('tabLog'), 7));
  for (final v in app.SL('vac')) {
    final applied = v['filled'] == true && v['paid'] == true;
    final ex = sv(v['examDate']);
    if (applied && ex.isNotEmpty && dleft(ex) >= 0 && dleft(ex) <= 7) add(Rem('exam:${v['id']}', 'exam', ex, sv(v['name']), '${tr('examDateL')} ${dLabel(ex)}', 7));
    final last = sv(v['last']);
    if (!applied && last.isNotEmpty && dleft(last) >= 0 && dleft(last) <= 5) add(Rem('vac:${v['id']}', 'vac', last, sv(v['name']), '${tr('lastDateL')} ${dLabel(last)}', 7));
    final cd = sv(v['correction']);
    if (cd.isNotEmpty && dleft(cd) >= 0 && dleft(cd) <= 3) add(Rem('corr:${v['id']}', 'vac', cd, sv(v['name']), '${tr('corrDate')} ${dLabel(cd)}', 7));
    final fresh = ((v['updates'] as List?) ?? []).where((u) => (u as Map)['seen'] != true).length;
    if (fresh > 0) add(Rem('upd:${v['id']}', 'vac', today, sv(v['name']), '$fresh ${tr('updNew')}', 7));
  }
  // household
  for (final g in app.L('groc')) {
    final r = sv(g['rem']);
    if (r.isEmpty || g['remDone'] == true || dleft(r) > 2) continue;
    add(Rem('hh:${g['id']}', 'hhitem', r, sv(g['i']), dLabel(r), 4, actionable: true));
  }
  final last = app.cylLast;
  if (app.cyl['booked'] != true && last.isNotEmpty) {
    final cyc = ni(app.cyl['cycle']) <= 0 ? 44 : ni(app.cyl['cycle']);
    final nd_ = fmtD(parseD(last).add(Duration(days: cyc)));
    if (dleft(nd_) <= 5) add(Rem('cyl:$nd_', 'cyl', nd_, tr('cylinder'), dleft(nd_) < 0 ? tr('cylOver') : tr('cylSoon'), 4, actionable: true));
  }
  for (final i in app.lowStock) {
    add(Rem('stock:${i['id']}', 'stock', today, sv(i['name']), '${num2(nd(i['qty']))} ${sv(i['unit'])} · ${tr('lowStock')}', 12));
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

class Act {
  final String date, text;
  final int nav;
  Act(this.date, this.text, this.nav);
}

/// Latest things that happened, read straight from the records.
List<Act> recentActivity({int limit = 8}) {
  final out = <Act>[];
  void add(String d, String t, int nav) {
    if (d.length >= 10) out.add(Act(d, t, nav));
  }

  for (final g in app.L('groc')) {
    add(sv(g['d']), '${sv(g['i'])} · ${inr(nd(g['a']))}', 4);
  }
  for (final r in app.refills) {
    add(sv(r['d']), '${tr('cylinder')} ${tr('refillDate').toLowerCase()}', 4);
  }
  for (final r in app.L('rent')) {
    if (nd(r['paid']) > 0) add(sv(r['date']), '${tr('rent')} · ${inr(nd(r['paid']))}', 2);
  }
  for (final e in app.L('bijli')) {
    if (nd(e['paid']) > 0) add(sv(e['date']), '${tr('bijli')} · ${inr(nd(e['paid']))}', 3);
  }
  app.milkAll.forEach((k, v) {
    final m = v as Map<String, dynamic>;
    if (nd(m['paid']) > 0) add(sv(m['date']), '${tr('milk')} · ${inr(nd(m['paid']))}', 1);
  });
  for (final s in app.L('shop')) {
    if (s['done'] == true) add(sv(s['doneDate']), '${tr('bought')}: ${sv(s['name'])}', 12);
  }
  for (final l in app.SL('log')) {
    add(sv(l['d']), '${tr('tabLog')} · ${fmtH(ni(l['min']) / 60)} · ${subjName(ni(l['subj']))}', 7);
  }
  for (final m in app.SL('mocks')) {
    add(sv(m['d']), '${tr('tabMock')} · ${sv(m['name'])}', 7);
  }
  for (final n in app.L('notes')) {
    add(sv(n['d']), '${tr('notesRec')} · ${sv(n['title'])}', 13);
  }
  for (final l in app.L('loans')) {
    ((l['pd'] as Map?) ?? {}).forEach((i, d) => add('$d', '${sv(l['name'])} · ${tr('paid')}', 5));
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out.take(limit).toList();
}

class Hit {
  final String module, title, sub;
  final int nav;
  Hit(this.module, this.title, this.sub, this.nav);
}

/// Search across every module.
List<Hit> searchAll(String q) {
  final s = q.trim().toLowerCase();
  if (s.length < 2) return [];
  final out = <Hit>[];
  bool m(Iterable<dynamic> parts) => parts.any((p) => '$p'.toLowerCase().contains(s));
  for (final g in app.L('groc')) {
    if (m([g['i'], g['s'], g['note'], g['cat']])) out.add(Hit(tr('hRecords'), sv(g['i']), '${dLabel(sv(g['d']))} · ${inr(nd(g['a']))}', 4));
  }
  for (final r in app.refills) {
    if (m([r['note'], tr('cylinder')])) out.add(Hit(tr('cylinder'), dLabel(sv(r['d'])), sv(r['note']), 4));
  }
  for (final x in app.L('shop')) {
    if (m([x['name']])) out.add(Hit(tr('shopList'), sv(x['name']), x['done'] == true ? tr('bought') : tr('hOpen'), 12));
  }
  for (final x in app.L('inv')) {
    if (m([x['name']])) out.add(Hit(tr('inventory'), sv(x['name']), '${num2(nd(x['qty']))} ${sv(x['unit'])}', 12));
  }
  for (final n in app.L('notes')) {
    if (m([n['title'], n['text']])) out.add(Hit(tr('notesRec'), sv(n['title']), dLabel(sv(n['d'])), 13));
  }
  for (final r in app.L('rent')) {
    if (m([r['note'], r['utr'], mLabel(sv(r['m']))])) out.add(Hit(tr('rent'), mLabel(sv(r['m'])), sv(r['note']), 2));
  }
  for (final e in app.L('bijli')) {
    if (m([e['note'], e['utr'], dLabel(sv(e['rdate']))])) out.add(Hit(tr('bijli'), dLabel(sv(e['rdate'])), sv(e['note']), 3));
  }
  app.milkAll.forEach((k, v) {
    final mm = v as Map<String, dynamic>;
    if (m([mm['note'], mm['utr'], mLabel(k)])) out.add(Hit(tr('milk'), mLabel(k), sv(mm['note']), 1));
  });
  for (final t in app.L('todos')) {
    if (m([t['t']])) out.add(Hit(tr('todo'), sv(t['t']), t['done'] == true ? tr('done') : tr('notDone'), 6));
  }
  for (final v in app.SL('vac')) {
    if (m([v['name']])) out.add(Hit(tr('vacancies'), sv(v['name']), sv(v['last']).isEmpty ? '' : dLabel(sv(v['last'])), 7));
  }
  for (final x in app.SL('subjects')) {
    if (m([x['name'], ...((x['topics'] as List).map((t) => (t as Map)['name']))])) out.add(Hit(tr('tabSubj'), sv(x['name']), '', 7));
  }
  for (final x in app.SL('mocks')) {
    if (m([x['name']])) out.add(Hit(tr('tabMock'), sv(x['name']), dLabel(sv(x['d'])), 7));
  }
  for (final l in app.L('loans')) {
    if (m([l['name'], l['app']])) out.add(Hit(tr('loan'), sv(l['name']), sv(l['app']), 5));
  }
  for (final l in app.L('loanArch')) {
    if (m([l['name'], l['app']])) out.add(Hit(tr('archived'), sv(l['name']), sv(l['app']), 5));
  }
  for (final o in app.L('others')) {
    if (m([o['n']])) out.add(Hit(tr('other'), sv(o['n']), inr(nd(o['a'])), 8));
  }
  return out.take(80).toList();
}
