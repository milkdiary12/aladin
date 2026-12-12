import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

// ---------------------------------------------------------------- RENT
class RentScreen extends StatefulWidget {
  const RentScreen({super.key});
  @override
  State<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends State<RentScreen> {
  String month = curM();
  final amt = TextEditingController();
  final paid = TextEditingController();
  final note = TextEditingController();
  String date = todayS();

  @override
  void initState() {
    super.initState();
    _defaults();
  }

  void _defaults() {
    final rows = [...app.L('rent')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    month = rows.isEmpty ? curM() : addM(sv(rows.last['m']), 1);
    amt.text = rows.isEmpty ? '' : num2(nd(rows.last['rent']));
    paid.clear();
    note.clear();
    date = todayS();
  }

  void _loadMonth(String m) {
    final ex = app.L('rent').where((r) => r['m'] == m).toList();
    if (ex.isNotEmpty) {
      amt.text = num2(nd(ex.first['rent']));
      paid.text = num2(nd(ex.first['paid']));
      note.text = sv(ex.first['note']);
      date = sv(ex.first['date']);
    }
  }

  void _save() {
    if (amt.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = {'m': month, 'rent': double.tryParse(amt.text) ?? 0, 'paid': double.tryParse(paid.text) ?? 0, 'date': date, 'note': note.text.trim()};
    final list = app.db['rent'] as List;
    final i = list.indexWhere((r) => (r as Map)['m'] == month);
    if (i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(_defaults);
  }

  @override
  Widget build(BuildContext context) {
    final items = app.withBal(app.L('rent'), rentAmt).reversed.toList();
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('rent'), sub: '${tr('landlord')}: ${app.svcName('rent')}', trailing: OutlinedButton(onPressed: () => showExport(context, 'rent'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addMonth')),
            row2(MonthDropdown(label: tr('month'), value: month, onChanged: (v) => setState(() {
                  month = v;
                  _loadMonth(v);
                })), field(amt, tr('rentAmt'), type: numType)),
            gap,
            row2(field(paid, tr('paidAmt'), type: numType), DateField(label: tr('payDate'), value: date, onChanged: (v) => setState(() => date = v))),
            gap,
            field(note, tr('note'), lines: 2),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: Text(tr('saveMonth')))),
          ])),
      sectionRow(context, tr('monthRecords')),
      if (items.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final x in items)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(mLabel(sv(x.e['m'])), style: const TextStyle(fontWeight: FontWeight.w800))),
                TextButton(onPressed: () => setState(() {
                      month = sv(x.e['m']);
                      _loadMonth(month);
                    }), child: Text(tr('edit'))),
              ]),
              kvRow(context, tr('rentAmt').replaceAll(' ₹', ''), inr(x.amt)),
              balanceRows(context, x.open, nd(x.e['paid']), x.close, paidDate: sv(x.e['date'])),
              if (sv(x.e['note']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${x.e['note']}”', style: TextStyle(fontStyle: FontStyle.italic, color: Theme.of(context).colorScheme.onSurfaceVariant))),
            ])),
    ]);
  }
}

// ---------------------------------------------------------------- ELECTRICITY
class BijliScreen extends StatefulWidget {
  const BijliScreen({super.key});
  @override
  State<BijliScreen> createState() => _BijliScreenState();
}

class _BijliScreenState extends State<BijliScreen> {
  String month = curM();
  final last = TextEditingController();
  final cur = TextEditingController();
  final rate = TextEditingController(text: '7.5');
  final adj = TextEditingController(text: '0');
  final paid = TextEditingController(text: '0');
  final note = TextEditingController();
  String date = todayS();
  bool lastLocked = false;

  @override
  void initState() {
    super.initState();
    final rows = [...app.L('bijli')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    month = rows.isEmpty ? curM() : addM(sv(rows.last['m']), 1);
    _prefill(month);
  }

  void _prefill(String m) {
    final rows = [...app.L('bijli')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    final ex = rows.where((r) => r['m'] == m).toList();
    final prev = rows.where((r) => sv(r['m']).compareTo(m) < 0).toList();
    if (ex.isNotEmpty) {
      final e = ex.first;
      last.text = num2(nd(e['last']));
      cur.text = num2(nd(e['cur']));
      rate.text = num2(nd(e['rate']));
      adj.text = num2(nd(e['adj']));
      paid.text = num2(nd(e['paid']));
      note.text = sv(e['note']);
      date = sv(e['date']);
    } else {
      last.text = prev.isEmpty ? '' : num2(nd(prev.last['cur']));
      cur.clear();
      rate.text = prev.isEmpty ? '7.5' : num2(nd(prev.last['rate']));
      adj.text = '0';
      paid.text = '0';
      note.clear();
      date = todayS();
    }
    lastLocked = prev.isNotEmpty;
  }

  void _save() {
    if (cur.text.isEmpty || last.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = {
      'm': month,
      'last': double.tryParse(last.text) ?? 0,
      'cur': double.tryParse(cur.text) ?? 0,
      'rate': double.tryParse(rate.text) ?? 0,
      'adj': double.tryParse(adj.text) ?? 0,
      'paid': double.tryParse(paid.text) ?? 0,
      'date': date,
      'note': note.text.trim(),
    };
    final list = app.db['bijli'] as List;
    final i = list.indexWhere((r) => (r as Map)['m'] == month);
    if (i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(() {
      month = addM(month, 1);
      _prefill(month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = double.tryParse(last.text) ?? 0, c = double.tryParse(cur.text) ?? 0, r = double.tryParse(rate.text) ?? 0, a = double.tryParse(adj.text) ?? 0;
    final units = c - l > 0 ? c - l : 0;
    final items = app.withBal(app.L('bijli'), bijliAmt).reversed.toList();
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('bijli'), sub: tr('bijliSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'bijli'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addReading')),
            row2(MonthDropdown(label: tr('month'), value: month, onChanged: (v) => setState(() {
                  month = v;
                  _prefill(v);
                })), field(rate, tr('rateU'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(field(last, tr('lastR'), type: numType, enabled: !lastLocked, onChanged: (_) => setState(() {})), field(cur, tr('curR'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(field(adj, tr('adj'), type: numType, onChanged: (_) => setState(() {})), field(paid, tr('paidAmt'), type: numType)),
            gap,
            row2(DateField(label: tr('payDate'), value: date, onChanged: (v) => setState(() => date = v)), field(note, tr('note'))),
            const SizedBox(height: 10),
            Text('${num2(units.toDouble())} ${tr('units')} × ₹${num2(r)} ${a == 0 ? '' : (a > 0 ? '+' : '−')} ${a == 0 ? '' : '₹${num2(a.abs())}'} = ${inr(units * r + a)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(tr('autoLast'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: Text(tr('saveMonth')))),
          ])),
      sectionRow(context, tr('monthRecords')),
      if (items.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final x in items)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(mLabel(sv(x.e['m'])), style: const TextStyle(fontWeight: FontWeight.w800))),
                TextButton(onPressed: () => setState(() {
                      month = sv(x.e['m']);
                      _prefill(month);
                    }), child: Text(tr('edit'))),
              ]),
              kvRow(context, '${num2(nd(x.e['cur']))} − ${num2(nd(x.e['last']))} = ${num2(nd(x.e['cur']) - nd(x.e['last']))} ${tr('units')} × ₹${num2(nd(x.e['rate']))}', inr((nd(x.e['cur']) - nd(x.e['last'])) * nd(x.e['rate']))),
              if (nd(x.e['adj']) != 0) kvRow(context, tr('adj').replaceAll(' (+/-)', ''), '${nd(x.e['adj']) > 0 ? '+' : ''}${inr(nd(x.e['adj']))}', vc: nd(x.e['adj']) > 0 ? Brand.miss : Brand.paid, top: true),
              kvRow(context, tr('total'), inr(x.amt), top: true),
              balanceRows(context, x.open, nd(x.e['paid']), x.close, paidDate: sv(x.e['date'])),
              if (sv(x.e['note']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${x.e['note']}”', style: TextStyle(fontStyle: FontStyle.italic, color: Theme.of(context).colorScheme.onSurfaceVariant))),
            ])),
    ]);
  }
}
