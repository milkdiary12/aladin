import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';
import 'loans.dart';
import 'study_track.dart';
import '../insights.dart';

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

  Widget _dash(BuildContext context, IconData icon, String title, String big, String sub, VoidCallback onTap, {Color? accent}) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant), boxShadow: const [BoxShadow(color: Color(0x0F2A1458), blurRadius: 10, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(icon, size: 20, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant))),
          ]),
          const SizedBox(height: 8),
          Text(big, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: accent ?? cs.onSurface)),
          const SizedBox(height: 2),
          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }

  void _quickAdd(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('hQuick'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final q in [
              ['hQuickTask', Icons.check_circle_outline, 'task'],
              ['hQuickExp', Icons.receipt_long_outlined, 'exp'],
              ['hQuickMilk', Icons.local_drink_outlined, 'milk'],
              ['hQuickRead', Icons.bolt_outlined, 'read'],
            ])
              ActionChip(
                avatar: Icon(q[1] as IconData, size: 18),
                label: Text(tr(q[0] as String)),
                onPressed: () {
                  Navigator.pop(ctx);
                  if (q[2] == 'task') _quickTask(context);
                  if (q[2] == 'exp') _quickExpense(context);
                  if (q[2] == 'milk') nav.value = 1;
                  if (q[2] == 'read') nav.value = 3;
                },
              ),
          ]),
        ]),
      ),
    );
  }

  void _quickTask(BuildContext context) {
    final t = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          field(t, tr('hTaskName')),
          gap,
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () {
                    if (t.text.trim().isEmpty) {
                      toast(ctx, tr('fillAll'));
                      return;
                    }
                    (app.db['todos'] as List).insert(0, {'t': t.text.trim(), 'cat': 'office', 'done': false, 'due': ''});
                    app.changed();
                    Navigator.pop(ctx);
                  },
                  child: Text(tr('add')))),
        ]),
      ),
    );
  }

  void _quickExpense(BuildContext context) {
    final n = TextEditingController(), a = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          row2(field(n, tr('item')), field(a, tr('amountL'), type: numType)),
          gap,
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () {
                    if (n.text.trim().isEmpty || a.text.isEmpty) {
                      toast(ctx, tr('fillAll'));
                      return;
                    }
                    (app.db['groc'] as List).add({'id': DateTime.now().millisecondsSinceEpoch, 'i': n.text.trim(), 's': '', 'a': double.tryParse(a.text) ?? 0, 'd': todayS(), 'bill': null, 'cat': 'other', 'note': '', 'rem': '', 'remDone': false});
                    app.changed();
                    Navigator.pop(ctx);
                  },
                  child: Text(tr('add')))),
        ]),
      ),
    );
  }

  void _showPending(BuildContext context, List<BillItem> bills) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .7),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text(tr('hPendList'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          if (bills.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('hAllPaid'))),
          for (final b in bills)
            GestureDetector(
                onTap: () {
                  Navigator.pop(ctx);
                  nav.value = b.nav;
                },
                child: _billTile(ctx, b)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = app.homeBills();
    final hhBills = all.where((b) => b.nav >= 1 && b.nav <= 4 && b.status != 'paid').toList();
    double hhPend = 0;
    for (final b in hhBills) {
      hhPend += b.amt;
    }
    final spend = app.monthSpend(curM()).values.fold<double>(0, (a, b) => a + b);
    final shop = app.pendingShopping + app.lowStock.length;
    final todos = app.L('todos').where((t) => t['done'] != true).toList();
    final todayS_ = todayS();
    final dueToday = todos.where((t) => sv(t['due']).isNotEmpty && sv(t['due']).compareTo(todayS_) <= 0).length;
    final vac = app.SL('vac');
    final applied = vac.where((v) => v['filled'] == true && v['paid'] == true).length;
    final nextExam = vac.where((v) => v['filled'] == true && v['paid'] == true && sv(v['examDate']).isNotEmpty && dleft(sv(v['examDate'])) >= 0).toList()..sort((a, b) => sv(a['examDate']).compareTo(sv(b['examDate'])));
    // next EMI / credit cycle across active loans
    String? emiLine;
    double emiAmt = 0;
    var emiDays = 99999;
    for (final l in app.activeLoans) {
      for (var i = 0; i < instCount(l); i++) {
        final st = marksOf(l)['$i'];
        if (st == 'paid' || st == 'lapsed') continue;
        final d = dleft(instDate(l, i));
        if (d < emiDays) {
          emiDays = d;
          emiAmt = instAmt(l, i);
          emiLine = sv(l['name']);
        }
        break;
      }
    }
    final rems = buildReminders().where((r) => !r.actionable).toList();
    final acts = recentActivity(limit: 6);

    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
        decoration: const BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(24), bottomRight: Radius.circular(24))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_greet(), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 4),
              Text('${_dateLine()} · ${_clock()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wb_sunny_outlined, size: 15, color: Colors.white70),
                const SizedBox(width: 6),
                Flexible(child: Text(weather.isEmpty ? '...' : weather, style: const TextStyle(color: Colors.white70, fontSize: 12))),
              ]),
            ]),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            _hb(Text(gLang == 'en' ? 'हिं' : 'EN', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)), () => app.setLang(gLang == 'en' ? 'hi' : 'en')),
            const SizedBox(width: 8),
            _hb(const Icon(Icons.search, color: Colors.white, size: 20), () => nav.value = 15),
            const SizedBox(width: 8),
            _hb(const Icon(Icons.settings_outlined, color: Colors.white, size: 20), () => nav.value = 9),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(onPressed: () => _quickAdd(context), icon: const Icon(Icons.add), label: Text(tr('hQuick'))),
        ),
      ),
      ..._reminders(context),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.45,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _dash(context, Icons.house_outlined, tr('hHousehold'), inr(spend), tr('hSpent'), () => nav.value = 10),
            _dash(context, Icons.receipt_long_outlined, tr('hPendBills'), '${hhBills.length}', hhBills.isEmpty ? tr('hAllPaid') : inr(hhPend), () => _showPending(context, hhBills), accent: hhBills.isEmpty ? Brand.paid : Brand.miss),
            _dash(context, Icons.shopping_basket_outlined, tr('hPendShop'), '$shop', app.lowStock.isEmpty ? tr('hOpen') : '${app.lowStock.length} ${tr('lowStock')}', () => nav.value = 12, accent: app.lowStock.isEmpty ? null : Brand.gold),
            _dash(context, Icons.check_circle_outline, tr('hTasks'), '${todos.length}', dueToday > 0 ? '$dueToday ${tr('hDueToday')}' : tr('hOpen'), () => nav.value = 6, accent: dueToday > 0 ? Brand.miss : null),
            _dash(context, Icons.school_outlined, tr('hStudy'), fmtH(hoursOn(todayS())), nextExam.isEmpty ? '${tr('today')} · ${vac.length - applied} ${tr('hVacTrack')}' : '${sv(nextExam.first['name'])} · ${dleft(sv(nextExam.first['examDate']))} ${tr('daysLeft')}', () => nav.value = 7),
            _dash(context, Icons.account_balance_wallet_outlined, tr('hLoans'), emiLine == null ? '-' : inr(emiAmt), emiLine == null ? tr('hNoEmi') : '$emiLine · ${emiDays < 0 ? tr('overdue') : emiDays == 0 ? tr('dueToday') : dLabel(fmtD(DateTime.now().add(Duration(days: emiDays))))}', () => nav.value = 5, accent: emiDays < 0 ? Brand.miss : null),
          ],
        ),
      ),
      if (rems.isNotEmpty) ...[
        sectionRow(context, tr('hUpcRem'), action: tr('seeAllR'), onAction: () => nav.value = 14),
        for (final r in rems.take(6))
          card(context,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              onTap: () => nav.value = r.nav,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)), Text(r.sub, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
                Text(dLabel(r.date), style: TextStyle(fontSize: 12, color: r.isLate ? Brand.miss : cs.onSurfaceVariant)),
              ])),
      ],
      if (acts.isNotEmpty) ...[
        sectionRow(context, tr('recentAct')),
        card(context,
            child: Column(children: [
              for (final a in acts)
                InkWell(
                  onTap: () => nav.value = a.nav,
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(child: Text(a.text, maxLines: 1, overflow: TextOverflow.ellipsis)), Text(dLabel(a.date), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant))])),
                ),
            ])),
      ],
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
    const icons = {1: Icons.local_drink_outlined, 2: Icons.house_outlined, 3: Icons.bolt_outlined, 5: Icons.account_balance_wallet_outlined};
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
