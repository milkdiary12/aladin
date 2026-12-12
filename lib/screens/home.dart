import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';
import 'loans.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String filt = 'all';
  String weather = '';
  Timer? _t;
  final studyKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
    _loadWeather();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _loadWeather() async {
    try {
      final lat = nd(app.profile['lat']), lon = nd(app.profile['lon']);
      final r = await http
          .get(Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code'))
          .timeout(const Duration(seconds: 8));
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final cur = j['current'] as Map<String, dynamic>;
      final code = ni(cur['weather_code']);
      String k = 'sunny';
      if (code >= 1 && code <= 3) k = 'cloudy';
      if (code == 45 || code == 48) k = 'foggy';
      if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) k = 'rainy';
      if (code >= 71 && code <= 77) k = 'snowy';
      if (code >= 95) k = 'stormy';
      if (mounted) setState(() => weather = '${nd(cur['temperature_2m']).round()}°C · ${tr(k)}');
    } catch (_) {
      if (mounted) setState(() => weather = tr('noWeather'));
    }
  }

  String _greet() {
    final h = DateTime.now().hour;
    final n = app.userName;
    if (gLang == 'hi') {
      final g = h < 12 ? 'शुभ प्रभात' : h < 17 ? 'शुभ दोपहर' : h < 21 ? 'शुभ संध्या' : 'शुभ रात्रि';
      return '$g,\n$n जी';
    }
    final g = h < 12 ? 'Good Morning' : h < 17 ? 'Good Afternoon' : h < 21 ? 'Good Evening' : 'Good Night';
    return '$g,\n$n Ji';
  }

  String _clock() {
    final d = DateTime.now();
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${pad(h)}:${pad(d.minute)} ${d.hour < 12 ? 'am' : 'pm'}';
  }

  String _dateLine() {
    final d = DateTime.now();
    const wEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const wHi = ['सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार'];
    final w = (gLang == 'hi' ? wHi : wEn)[d.weekday - 1];
    return '$w, ${dLabel(fmtD(d))}';
  }

  List<Map<String, String>> _studyItems() {
    final items = <Map<String, String>>[];
    final vac = app.SL('vac');
    final ex = vac.where((v) => v['filled'] == true && v['paid'] == true && sv(v['examDate']).isNotEmpty && dleft(sv(v['examDate'])) >= 0).toList()..sort((a, b) => sv(a['examDate']).compareTo(sv(b['examDate'])));
    for (final e in ex) {
      items.add({'n': sv(e['name']), 'tag': 'exam', 'sub': '${dLabel(sv(e['examDate']))} · ${dleft(sv(e['examDate']))} ${tr('daysLeft')}'});
    }
    String lastIn(Map<String, dynamic> v) => sv(v['last']).isEmpty ? '' : '${tr('lastIn')} ${dleft(sv(v['last']))} ${tr('days')}';
    for (final v in vac) {
      if (v['filled'] != true) {
        items.add({'n': sv(v['name']), 'tag': 'fill', 'sub': lastIn(v)});
      } else if (v['paid'] != true) {
        items.add({'n': sv(v['name']), 'tag': 'fee', 'sub': '${lastIn(v)} · ${inr(nd(v['fee']))}'});
      }
      final fresh = ((v['updates'] as List?) ?? []).where((u) => (u as Map)['seen'] != true).length;
      if (fresh > 0) items.add({'n': sv(v['name']), 'tag': 'upd', 'sub': '$fresh ${tr('updNew')}'});
    }
    final pend = (app.study['pending'] as List).length;
    if (pend > 0) items.add({'n': tr('pending'), 'tag': 'pend', 'sub': '$pend ${tr('newFound')}'});
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = app.homeBills();
    final study = _studyItems();
    int cnt(String s) => all.where((b) => b.status == s).length;
    const order = {'upcoming': 0, 'missed': 1, 'paid': 2};
    final list = (filt == 'all' ? all : all.where((b) => b.status == filt).toList())..sort((a, b) => order[a.status]!.compareTo(order[b.status]!));
    final openTodos = app.L('todos').where((t) => t['done'] != true).take(3).toList();

    Widget tile(String k, int n, Color c) {
      final active = filt == k;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (k == 'exams') {
              Scrollable.ensureVisible(studyKey.currentContext!, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
              return;
            }
            setState(() => filt = active ? 'all' : k);
          },
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: active ? cs.primaryContainer : cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: active ? cs.primary : cs.outlineVariant, width: 1.5)),
            child: Column(children: [
              Text('$n', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c)),
              Text(tr(k), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      );
    }

    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        decoration: const BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_greet(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 4),
              Text(_dateLine(), style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.wb_sunny_outlined, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Flexible(child: Text(weather.isEmpty ? '...' : weather, style: const TextStyle(color: Colors.white, fontSize: 12))),
                ]),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              _hb(Text(gLang == 'en' ? 'हिं' : 'EN', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)), () => app.setLang(gLang == 'en' ? 'hi' : 'en')),
              const SizedBox(width: 8),
              _hb(const Icon(Icons.checklist_rounded, color: Colors.white, size: 20), () => nav.value = 6),
              const SizedBox(width: 8),
              _hb(const Icon(Icons.settings_rounded, color: Colors.white, size: 20), () => nav.value = 9),
            ]),
            const SizedBox(height: 10),
            Text(_clock(), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
        child: Row(children: [
          tile('upcoming', cnt('upcoming'), Brand.up),
          tile('missed', cnt('missed'), Brand.miss),
          tile('paid', cnt('paid'), Brand.paid),
          tile('exams', study.length, const Color(0xFF9A6200)),
        ]),
      ),
      ..._reminders(context),
      sectionRow(context, filt == 'all' ? tr('billsThis') : tr(filt), action: filt == 'all' ? null : tr('showAll'), onAction: () => setState(() => filt = 'all')),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing'), style: TextStyle(color: cs.onSurfaceVariant)))),
      for (final b in list) _billTile(context, b),
      sectionRow(context, tr('todayTasks'), action: tr('seeAll'), onAction: () => nav.value = 6),
      card(context,
          child: openTodos.isEmpty
              ? Text(tr('allClear'))
              : Column(children: [
                  for (final t in openTodos)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [const Icon(Icons.radio_button_unchecked, size: 20), const SizedBox(width: 10), Expanded(child: Text(sv(t['t']))), Text(tr(sv(t['cat'])), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))])),
                ])),
      Container(key: studyKey, child: sectionRow(context, tr('studyExams'), action: tr('seeAll'), onAction: () => nav.value = 7)),
      if (study.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('allClear'), style: TextStyle(color: cs.onSurfaceVariant)))),
      for (final s in study)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            onTap: () {
              studyTab.value = s['tag'] == 'exam' ? 'exams' : 'vac';
              nav.value = 7;
            },
            child: Row(children: [
              _icon(Icons.school_rounded),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s['n']!, style: const TextStyle(fontWeight: FontWeight.w600)), Text(s['sub']!, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
              tagChip(tr(const {'exam': 'examTag', 'fill': 'homeFill', 'fee': 'homeFee', 'upd': 'updNew', 'pend': 'vacancies'}[s['tag']] ?? 'examTag'), s['tag'] == 'exam' || s['tag'] == 'upd' ? 'upcoming' : 'gold'),
            ])),
      const SizedBox(height: 20),
    ]);
  }


  List<Widget> _reminders(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final out = <Widget>[];
    // EMI prompts: due today, forgotten or marked "not yet paid".
    for (final l in app.activeLoans) {
      final p = promptIdx(l);
      if (p.isEmpty) continue;
      final i = p.first;
      final st = instStatus(l, i);
      out.add(Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: instColor(st).withOpacity(.14), borderRadius: BorderRadius.circular(16), border: Border.all(color: instColor(st).withOpacity(.5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.notifications_active_rounded, color: instColor(st), size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('${tr('payYourEmi')} · ${sv(l['name'])}', style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 2),
          Text('${dLabel(instDate(l, i))} · ${instAmt(l, i) > 0 ? inr(instAmt(l, i)) : '-'} · ${instLabel(st)}${p.length > 1 ? ' · ${p.length} ${tr('emisPending')}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.paid, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                onPressed: () {
                  markInst(l, i, 'paid');
                  app.changed();
                },
                child: Text(tr('paid'))),
            OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                onPressed: () {
                  markInst(l, i, 'notyet');
                  app.changed();
                },
                child: Text(tr('notYet'))),
            OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                onPressed: () {
                  markInst(l, i, 'lapsed');
                  app.changed();
                },
                child: Text(tr('lapsed'))),
          ]),
        ]),
      ));
    }
    // Household item reminders.
    for (final g in app.L('groc')) {
      final r = sv(g['rem']);
      if (r.isEmpty || g['remDone'] == true || dleft(r) > 2) continue;
      final late = dleft(r) < 0;
      final c = late ? Brand.miss : Brand.gold;
      out.add(Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(color: c.withOpacity(.14), borderRadius: BorderRadius.circular(16), border: Border.all(color: c.withOpacity(.5))),
        child: Row(children: [
          Icon(Icons.shopping_basket_rounded, color: c),
          const SizedBox(width: 8),
          Expanded(child: Text('${sv(g['i'])} · ${dLabel(r)}', style: const TextStyle(fontWeight: FontWeight.w700))),
          TextButton(onPressed: () {
            g['remDone'] = true;
            app.changed();
          }, child: Text(tr('done'))),
        ]),
      ));
    }
    // Cylinder reminder.
    final cyl = app.cyl;
    if (cyl['booked'] != true && app.cylLast.isNotEmpty) {
      final cycle = ni(cyl['cycle']) <= 0 ? 44 : ni(cyl['cycle']);
      final left = dleft(fmtD(parseD(app.cylLast).add(Duration(days: cycle))));
      if (left <= 5) {
        final c = left < 0 ? Brand.miss : Brand.gold;
        out.add(GestureDetector(
          onTap: () => nav.value = 4,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.withOpacity(.14), borderRadius: BorderRadius.circular(16), border: Border.all(color: c.withOpacity(.5))),
            child: Row(children: [
              Icon(Icons.local_fire_department_rounded, color: c),
              const SizedBox(width: 8),
              Expanded(child: Text('${left < 0 ? tr('cylOver') : tr('cylSoon')} · ${left < 0 ? -left : left} ${tr('days')}', style: const TextStyle(fontWeight: FontWeight.w700))),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ));
      }
    }
    return out;
  }

  Widget _hb(Widget child, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(width: 38, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(12)), child: child),
      );

  Widget _icon(IconData i) => Container(width: 42, height: 42, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(13)), child: Icon(i, color: Theme.of(context).colorScheme.primary));

  Widget _billTile(BuildContext context, BillItem b) {
    final cs = Theme.of(context).colorScheme;
    const icons = {1: Icons.local_drink_rounded, 2: Icons.house_rounded, 3: Icons.bolt_rounded, 5: Icons.credit_card_rounded};
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: b.status == 'missed' ? Brand.miss : cs.outlineVariant)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => nav.value = b.nav,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            _icon(icons[b.nav] ?? Icons.receipt_long),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(b.title, style: const TextStyle(fontWeight: FontWeight.w600)), Text(b.sub, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(inr(b.amt), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)), const SizedBox(height: 3), tagChip(tr(b.status), b.status)]),
          ]),
        ),
      ),
    );
  }
}
