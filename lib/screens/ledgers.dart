import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

double _openBefore(List<Bal> rows, String month) {
  double open = 0;
  for (final r in rows) {
    if (sv(r.e['m']).compareTo(month) < 0) open = r.close;
  }
  return open;
}

// ---------------------------------------------------------------- RENT
class RentScreen extends StatefulWidget {
  const RentScreen({super.key});
  @override
  State<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends State<RentScreen> {
  String month = curM();
  late final base = TextEditingController(text: nd(app.db['rentBase']) > 0 ? num2(nd(app.db['rentBase'])) : '');
  final amt = TextEditingController();
  final paid = TextEditingController();
  final utr = TextEditingController();
  final note = TextEditingController();
  String date = todayS();
  String mode = 'online';

  @override
  void initState() {
    super.initState();
    _defaults();
  }

  void _defaults() {
    final rows = [...app.L('rent')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    month = rows.isEmpty ? curM() : addM(sv(rows.last['m']), 1);
    final b = nd(app.db['rentBase']);
    amt.text = b > 0 ? num2(b) : (rows.isEmpty ? '' : num2(nd(rows.last['rent'])));
    paid.clear();
    utr.clear();
    note.clear();
    date = todayS();
    mode = 'online';
  }

  void _loadMonth(String m) {
    final ex = app.L('rent').where((r) => r['m'] == m).toList();
    if (ex.isNotEmpty) {
      final e = ex.first;
      amt.text = num2(nd(e['rent']));
      paid.text = num2(nd(e['paid']));
      note.text = sv(e['note']);
      date = sv(e['date']);
      mode = sv(e['mode']).isEmpty ? 'online' : sv(e['mode']);
      utr.text = sv(e['utr']);
    } else {
      final b = nd(app.db['rentBase']);
      amt.text = b > 0 ? num2(b) : amt.text;
      paid.clear();
      utr.clear();
      note.clear();
      date = todayS();
    }
  }

  void _save() {
    if (amt.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = {
      'm': month,
      'rent': double.tryParse(amt.text) ?? 0,
      'paid': double.tryParse(paid.text) ?? 0,
      'date': date,
      'mode': mode,
      'utr': mode == 'cash' ? '' : utr.text.trim(),
      'note': note.text.trim(),
    };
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
    final allRows = app.withBal(app.L('rent'), rentAmt);
    final items = allRows.reversed.toList();
    final others = app.withBal(app.L('rent').where((r) => r['m'] != month).toList(), rentAmt);
    final open = _openBefore(others, month);
    final bill = double.tryParse(amt.text) ?? 0;
    final pd = double.tryParse(paid.text) ?? 0;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('rent'), sub: '${tr('landlord')}: ${app.svcName('rent')}', trailing: OutlinedButton(onPressed: () => showExport(context, 'rent'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('stdRent')),
            field(base, tr('rentAmt'), type: numType, onChanged: (v) {
              app.db['rentBase'] = double.tryParse(v) ?? 0;
              app.changed();
              if (app.L('rent').every((r) => r['m'] != month)) setState(() => amt.text = v);
            }),
            const SizedBox(height: 6),
            Text(tr('stdRentHelp'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addMonth')),
            row2(MonthDropdown(label: tr('month'), value: month, onChanged: (v) => setState(() {
                  month = v;
                  _loadMonth(v);
                })), field(amt, tr('rentAmt'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(field(paid, tr('paidAmt'), type: numType, onChanged: (_) => setState(() {})), DateField(label: tr('payDate'), value: date, onChanged: (v) => setState(() => date = v))),
            gap,
            payMethodRow(mode, utr, (m) => setState(() {
                  mode = m;
                  if (m == 'cash') utr.clear();
                }), (_) {}),
            gap,
            field(note, tr('note'), lines: 2),
            adjustCard(context, open, bill, pd),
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
                IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                      month = sv(x.e['m']);
                      _loadMonth(month);
                    })),
                IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss),
                    onPressed: () async {
                      if (await confirmDelete(context)) {
                        (app.db['rent'] as List).removeWhere((r) => (r as Map)['m'] == x.e['m']);
                        app.changed();
                        setState(_defaults);
                        if (mounted) toast(context, tr('deletedT'));
                      }
                    }),
              ]),
              kvRow(context, tr('rentAmt').replaceAll(' ₹', ''), inr(x.amt)),
              balanceRows(context, x.open, nd(x.e['paid']), x.close, paidDate: sv(x.e['date'])),
              if (nd(x.e['paid']) > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${x.e['mode'] == 'cash' ? tr('cash') : tr('online')}${x.e['mode'] != 'cash' && sv(x.e['utr']).isNotEmpty ? ' · UTR ${x.e['utr']}' : ''}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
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
  String rdate = todayS(); // date of the current reading
  String ldate = ''; // date of the previous reading
  final last = TextEditingController();
  final cur = TextEditingController();
  final rate = TextEditingController(text: '7.5');
  final adj = TextEditingController(text: '0');
  final paid = TextEditingController(text: '0');
  final utr = TextEditingController();
  final note = TextEditingController();
  String payDate = todayS();
  String mode = 'online';
  bool lastLocked = false;

  String get month => rdate.substring(0, 7);

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  List<Map<String, dynamic>> _sorted() => [...app.L('bijli')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));

  /// Fill the form for the month of the chosen reading date. If an entry exists it is loaded for editing,
  /// otherwise the previous reading and its date come from the last saved month.
  void _prefill() {
    final rows = _sorted();
    final ex = rows.where((r) => r['m'] == month).toList();
    final prev = rows.where((r) => sv(r['m']).compareTo(month) < 0).toList();
    if (ex.isNotEmpty) {
      final e = ex.first;
      last.text = num2(nd(e['last']));
      ldate = sv(e['ldate']);
      cur.text = num2(nd(e['cur']));
      rate.text = num2(nd(e['rate']));
      adj.text = num2(nd(e['adj']));
      paid.text = num2(nd(e['paid']));
      payDate = sv(e['date']).isEmpty ? todayS() : sv(e['date']);
      mode = sv(e['mode']).isEmpty ? 'online' : sv(e['mode']);
      utr.text = sv(e['utr']);
      note.text = sv(e['note']);
    } else {
      if (prev.isNotEmpty) {
        last.text = num2(nd(prev.last['cur']));
        ldate = sv(prev.last['rdate']);
        rate.text = num2(nd(prev.last['rate']));
      } else {
        last.clear();
        ldate = '';
      }
      cur.clear();
      adj.text = '0';
      paid.text = '0';
      utr.clear();
      note.clear();
      payDate = todayS();
      mode = 'online';
    }
    lastLocked = prev.isNotEmpty;
  }

  void _loadEntry(Map<String, dynamic> e) {
    rdate = sv(e['rdate']).isEmpty ? '${e['m']}-01' : sv(e['rdate']);
    _prefill();
  }

  void _save() {
    if (cur.text.isEmpty || last.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = {
      'm': month,
      'last': double.tryParse(last.text) ?? 0,
      'ldate': ldate,
      'cur': double.tryParse(cur.text) ?? 0,
      'rdate': rdate,
      'rate': double.tryParse(rate.text) ?? 0,
      'adj': double.tryParse(adj.text) ?? 0,
      'paid': double.tryParse(paid.text) ?? 0,
      'date': payDate,
      'mode': mode,
      'utr': mode == 'cash' ? '' : utr.text.trim(),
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
      rdate = todayS();
      _prefill();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = double.tryParse(last.text) ?? 0, c = double.tryParse(cur.text) ?? 0, r = double.tryParse(rate.text) ?? 0, a = double.tryParse(adj.text) ?? 0;
    final units = c - l > 0 ? c - l : 0.0;
    final bill = units * r + a;
    final others = app.withBal(app.L('bijli').where((x) => x['m'] != month).toList(), bijliAmt);
    final open = _openBefore(others, month);
    final items = app.withBal(app.L('bijli'), bijliAmt).reversed.toList();
    final days = (ldate.isNotEmpty) ? parseD(rdate).difference(parseD(ldate)).inDays : null;

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('bijli'), sub: tr('bijliSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'bijli'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addReading')),
            DateField(label: tr('readDate'), value: rdate, onChanged: (v) => setState(() {
                  rdate = v;
                  _prefill();
                })),
            gap,
            field(cur, tr('curR'), type: numType, onChanged: (_) => setState(() {})),
            gap,
            if (lastLocked)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withOpacity(.6), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('lastAuto'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                    Text('${last.text}${ldate.isEmpty ? '' : '  ·  ${dLabel(ldate)}'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    if (days != null) Text('$days ${tr('days')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ])),
                  TextButton(onPressed: () => setState(() => lastLocked = false), child: Text(tr('change'))),
                ]),
              )
            else
              row2(field(last, tr('lastR'), type: numType, onChanged: (_) => setState(() {})), DateField(label: tr('lastReadDate'), value: ldate, onChanged: (v) => setState(() => ldate = v))),
            gap,
            row2(field(rate, tr('rateU'), type: numType, onChanged: (_) => setState(() {})), field(adj, tr('adj'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(field(paid, tr('paidAmt'), type: numType, onChanged: (_) => setState(() {})), DateField(label: tr('payDate'), value: payDate, onChanged: (v) => setState(() => payDate = v))),
            gap,
            payMethodRow(mode, utr, (m) => setState(() {
                  mode = m;
                  if (m == 'cash') utr.clear();
                }), (_) {}),
            gap,
            field(note, tr('note')),
            const SizedBox(height: 10),
            Text('${num2(units)} ${tr('units')} × ₹${num2(r)} ${a == 0 ? '' : (a > 0 ? '+' : '−')} ${a == 0 ? '' : '₹${num2(a.abs())}'} = ${inr(bill)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            adjustCard(context, open, bill, double.tryParse(paid.text) ?? 0),
            const SizedBox(height: 6),
            Text(tr('autoLast'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _save, child: Text(tr('saveMonth')))),
          ])),
      sectionRow(context, tr('monthRecords')),
      if (items.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final x in items) _entry(context, x),
    ]);
  }

  Widget _entry(BuildContext context, Bal x) {
    final cs = Theme.of(context).colorScheme;
    final e = x.e;
    final u = nd(e['cur']) - nd(e['last']);
    final ld = sv(e['ldate']), rd = sv(e['rdate']);
    final span = ld.isNotEmpty && rd.isNotEmpty ? '${dLabel(ld)} → ${dLabel(rd)} (${parseD(rd).difference(parseD(ld)).inDays} ${tr('days')})' : (rd.isNotEmpty ? dLabel(rd) : '');
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(mLabel(sv(e['m'])), style: const TextStyle(fontWeight: FontWeight.w800))),
            IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() => _loadEntry(e))),
            IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss),
                onPressed: () async {
                  if (await confirmDelete(context)) {
                    (app.db['bijli'] as List).removeWhere((r) => (r as Map)['m'] == e['m']);
                    app.changed();
                    setState(() {
                      rdate = todayS();
                      _prefill();
                    });
                    if (mounted) toast(context, tr('deletedT'));
                  }
                }),
          ]),
          if (span.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(span, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          kvRow(context, '${num2(nd(e['cur']))} − ${num2(nd(e['last']))} = ${num2(u)} ${tr('units')} × ₹${num2(nd(e['rate']))}', inr(u * nd(e['rate']))),
          if (nd(e['adj']) != 0) kvRow(context, tr('adj').replaceAll(' (+/-)', ''), '${nd(e['adj']) > 0 ? '+' : ''}${inr(nd(e['adj']))}', vc: nd(e['adj']) > 0 ? Brand.miss : Brand.paid, top: true),
          kvRow(context, tr('total'), inr(x.amt), top: true),
          balanceRows(context, x.open, nd(e['paid']), x.close, paidDate: sv(e['date'])),
          if (nd(e['paid']) > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${e['mode'] == 'cash' ? tr('cash') : tr('online')}${e['mode'] != 'cash' && sv(e['utr']).isNotEmpty ? ' · UTR ${e['utr']}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          if (sv(e['note']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${e['note']}”', style: TextStyle(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant))),
        ]));
  }
}
