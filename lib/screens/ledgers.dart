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

/// Small editable details card (property, landlord, provider, meter ...). Saved into hhInfo as you type.
class InfoCard extends StatefulWidget {
  final String title;
  final List<List<dynamic>> fields; // [key, label, numeric?]
  const InfoCard({super.key, required this.title, required this.fields});
  @override
  State<InfoCard> createState() => _InfoCardState();
}

class _InfoCardState extends State<InfoCard> {
  late final Map<String, TextEditingController> c = {for (final f in widget.fields) f[0] as String: TextEditingController(text: sv(app.hhInfo[f[0]]))};
  bool open = false;

  @override
  Widget build(BuildContext context) {
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => setState(() => open = !open),
            child: Row(children: [Expanded(child: stitle(widget.title)), Icon(open ? Icons.expand_less : Icons.expand_more)]),
          ),
          if (open)
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: field(c[f[0]]!, f[1] as String, type: f[2] == true ? TextInputType.number : null, onChanged: (v) {
                  app.hhInfo[f[0] as String] = f[2] == true ? (int.tryParse(v) ?? 0) : v.trim();
                  app.changed();
                }),
              ),
        ]));
  }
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
  final part = TextEditingController();
  final utr = TextEditingController();
  final note = TextEditingController();
  String date = todayS();
  String mode = 'online';
  String choice = 'no';
  bool touched = false; // adjustment preview shows only while an entry is being made

  @override
  void initState() {
    super.initState();
    _defaults();
  }

  void _defaults() {
    final rows = [...app.L('rent')]..sort((a, b) => sv(a['m']).compareTo(sv(b['m'])));
    month = rows.isEmpty ? curM() : addM(sv(rows.last['m']), 1);
    final b = nd(app.db['rentBase']);
    amt.text = b > 0 ? num2(b) : '';
    part.clear();
    utr.clear();
    note.clear();
    date = todayS();
    mode = 'online';
    choice = 'no';
    touched = false;
  }

  double get _open {
    final others = app.withBal(app.L('rent').where((r) => r['m'] != month).toList(), rentAmt);
    return _openBefore(others, month);
  }

  void _loadMonth(String m) {
    final ex = app.L('rent').where((r) => r['m'] == m).toList();
    touched = true;
    if (ex.isNotEmpty) {
      final e = ex.first;
      amt.text = num2(nd(e['rent']));
      note.text = sv(e['note']);
      date = sv(e['date']).isEmpty ? todayS() : sv(e['date']);
      mode = sv(e['mode']).isEmpty ? 'online' : sv(e['mode']);
      utr.text = sv(e['utr']);
      final due = _open + nd(e['rent']);
      choice = choiceOf(e, due);
      part.text = choice == 'part' ? num2(nd(e['paid'])) : '';
    } else {
      final b = nd(app.db['rentBase']);
      amt.text = b > 0 ? num2(b) : '';
      part.clear();
      utr.clear();
      note.clear();
      date = todayS();
      choice = 'no';
    }
  }

  void _save() {
    if (amt.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final bill = double.tryParse(amt.text) ?? 0;
    final paid = paidFor(choice, _open + bill, part);
    final row = {
      'm': month,
      'rent': bill,
      'paid': paid,
      'date': paid > 0 ? date : '',
      'mode': paid > 0 ? mode : '',
      'utr': paid > 0 && mode != 'cash' ? utr.text.trim() : '',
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
    final items = app.withBal(app.L('rent'), rentAmt).reversed.toList();
    final open = _open;
    final bill = double.tryParse(amt.text) ?? 0;
    final pd = paidFor(choice, open + bill, part);
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('rent'), sub: '${tr('landlord')}: ${app.svcName('rent')}', trailing: OutlinedButton(onPressed: () => showExport(context, 'rent'), child: Text(tr('export')))),
      InfoCard(title: tr('hDetails'), fields: [
        ['property', tr('propertyL'), false],
        ['landlord', tr('landlordL'), false],
        ['rentDue', tr('rentDueDay'), true],
      ]),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('stdRent')),
            field(base, tr('rentAmt'), type: numType, onChanged: (v) {
              app.db['rentBase'] = double.tryParse(v) ?? 0;
              app.changed();
              if (app.L('rent').every((r) => r['m'] != month) && !touched) setState(() => amt.text = v);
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
                })), field(amt, tr('rentAmt'), type: numType, onChanged: (_) => setState(() => touched = true))),
            gap,
            payChooser(context, choice, open + bill, (v) => setState(() {
                  choice = v;
                  touched = true;
                }), part, onPart: (_) => setState(() => touched = true)),
            if (choice != 'no') ...[
              gap,
              row2(DateField(label: tr('payDate'), value: date, onChanged: (v) => setState(() => date = v)), const SizedBox()),
              gap,
              payMethodRow(mode, utr, (m) => setState(() {
                    mode = m;
                    if (m == 'cash') utr.clear();
                  }), (_) {}),
            ],
            gap,
            field(note, tr('note'), lines: 2, onChanged: (_) => touched = true),
            if (touched) adjustCard(context, open, bill, pd),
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
  final rate = TextEditingController();
  final adj = TextEditingController();
  final part = TextEditingController();
  final utr = TextEditingController();
  final note = TextEditingController();
  String payDate = todayS();
  String mode = 'online';
  String choice = 'no';
  bool lastLocked = false;
  bool touched = false;
  int? editId;

  @override
  void initState() {
    super.initState();
    _fresh();
  }

  List<Map<String, dynamic>> _sorted() => [...app.L('bijli')]..sort((a, b) => sv(a['rdate']).compareTo(sv(b['rdate'])));

  /// Empty form. The previous reading and its date come from the most recent saved bill.
  void _fresh({String? keepRate}) {
    final rows = _sorted();
    editId = null;
    touched = false;
    rdate = todayS();
    cur.clear();
    adj.clear();
    part.clear();
    utr.clear();
    note.clear();
    payDate = todayS();
    mode = 'online';
    choice = 'no';
    if (rows.isNotEmpty) {
      last.text = num2(nd(rows.last['cur']));
      ldate = sv(rows.last['rdate']);
      rate.text = keepRate ?? num2(nd(rows.last['rate']));
      lastLocked = true;
    } else {
      last.clear();
      ldate = '';
      rate.clear();
      lastLocked = false;
    }
  }

  double get _open {
    final others = app.withBal(app.L('bijli').where((x) => x['id'] != editId).toList(), bijliAmt, sortKey: 'rdate');
    double open = 0;
    for (final r in others) {
      if (sv(r.e['rdate']).compareTo(rdate) <= 0) open = r.close;
    }
    return open;
  }

  double get _bill {
    final l = double.tryParse(last.text) ?? 0, c = double.tryParse(cur.text) ?? 0, r = double.tryParse(rate.text) ?? 0, a = double.tryParse(adj.text) ?? 0;
    return (c - l > 0 ? c - l : 0) * r + a;
  }

  void _loadEntry(Map<String, dynamic> e) {
    editId = ni(e['id']);
    touched = true;
    rdate = sv(e['rdate']);
    ldate = sv(e['ldate']);
    last.text = num2(nd(e['last']));
    cur.text = num2(nd(e['cur']));
    rate.text = num2(nd(e['rate']));
    adj.text = nd(e['adj']) == 0 ? '' : num2(nd(e['adj']));
    note.text = sv(e['note']);
    payDate = sv(e['date']).isEmpty ? todayS() : sv(e['date']);
    mode = sv(e['mode']).isEmpty ? 'online' : sv(e['mode']);
    utr.text = sv(e['utr']);
    lastLocked = false;
    final due = _open + bijliAmt(e);
    choice = choiceOf(e, due);
    part.text = choice == 'part' ? num2(nd(e['paid'])) : '';
  }

  void _save() {
    if (cur.text.isEmpty || last.text.isEmpty || rdate.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    if (ldate.isNotEmpty && ldate.compareTo(rdate) > 0) {
      toast(context, tr('fillAll'));
      return;
    }
    final paid = paidFor(choice, _open + _bill, part);
    final row = <String, dynamic>{
      'id': editId ?? DateTime.now().millisecondsSinceEpoch,
      'm': rdate.substring(0, 7),
      'last': double.tryParse(last.text) ?? 0,
      'ldate': ldate,
      'cur': double.tryParse(cur.text) ?? 0,
      'rdate': rdate,
      'rate': double.tryParse(rate.text) ?? 0,
      'adj': double.tryParse(adj.text) ?? 0,
      'paid': paid,
      'date': paid > 0 ? payDate : '',
      'mode': paid > 0 ? mode : '',
      'utr': paid > 0 && mode != 'cash' ? utr.text.trim() : '',
      'note': note.text.trim(),
    };
    final list = app.db['bijli'] as List;
    final i = list.indexWhere((r) => (r as Map)['id'] == editId);
    if (editId != null && i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(() => _fresh(keepRate: rate.text));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = double.tryParse(rate.text) ?? 0, a = double.tryParse(adj.text) ?? 0;
    final units = (double.tryParse(cur.text) ?? 0) - (double.tryParse(last.text) ?? 0);
    final u = units > 0 ? units : 0.0;
    final open = _open, bill = _bill;
    final items = app.bijliBal().reversed.toList();
    final days = ldate.isNotEmpty && rdate.isNotEmpty ? parseD(rdate).difference(parseD(ldate)).inDays : null;
    void t() => setState(() => touched = true);

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('bijli'), sub: tr('bijliSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'bijli'), child: Text(tr('export')))),
      InfoCard(title: tr('hDetails'), fields: [
        ['provider', tr('providerL'), false],
        ['meter', tr('meterL'), false],
        ['elecDue', tr('elecDueDay'), true],
      ]),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editId == null ? tr('addReading') : tr('editEntry')),
            DateField(label: tr('readDate'), value: rdate, onChanged: (v) => setState(() {
                  rdate = v;
                  touched = true;
                })),
            gap,
            field(cur, tr('curR'), type: numType, onChanged: (_) => t()),
            gap,
            if (lastLocked)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.surfaceContainerHighest.withOpacity(.6), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('lastAuto'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                    Text('${last.text}${ldate.isEmpty ? '' : '  ·  ${dLabel(ldate)}'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    if (days != null && days >= 0) Text('$days ${tr('days')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ])),
                  TextButton(onPressed: () => setState(() => lastLocked = false), child: Text(tr('change'))),
                ]),
              )
            else
              row2(field(last, tr('lastR'), type: numType, onChanged: (_) => t()), DateField(label: tr('lastReadDate'), value: ldate, onChanged: (v) => setState(() {
                    ldate = v;
                    touched = true;
                  }))),
            gap,
            row2(field(rate, tr('rateU'), type: numType, onChanged: (_) => t()), field(adj, tr('adj'), type: const TextInputType.numberWithOptions(decimal: true, signed: true), onChanged: (_) => t())),
            gap,
            payChooser(context, choice, open + bill, (v) => setState(() {
                  choice = v;
                  touched = true;
                }), part, onPart: (_) => t()),
            if (choice != 'no') ...[
              gap,
              row2(DateField(label: tr('payDate'), value: payDate, onChanged: (v) => setState(() => payDate = v)), const SizedBox()),
              gap,
              payMethodRow(mode, utr, (m) => setState(() {
                    mode = m;
                    if (m == 'cash') utr.clear();
                  }), (_) {}),
            ],
            gap,
            field(note, tr('note'), onChanged: (_) => touched = true),
            if (touched) ...[
              const SizedBox(height: 10),
              Text('${num2(u)} ${tr('units')} × ₹${num2(r)} ${a == 0 ? '' : (a > 0 ? '+' : '−')} ${a == 0 ? '' : '₹${num2(a.abs())}'} = ${inr(bill)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              adjustCard(context, open, bill, paidFor(choice, open + bill, part)),
            ],
            gap,
            Row(children: [
              if (editId != null) ...[
                OutlinedButton(onPressed: () => setState(() => _fresh(keepRate: rate.text)), child: Text(tr('cancel'))),
                const SizedBox(width: 10),
              ],
              Expanded(child: FilledButton(onPressed: _save, child: Text(tr('saveMonth')))),
            ]),
          ])),
      sectionRow(context, tr('monthRecords')),
      if (items.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (var k = 0; k < items.length; k++) _entry(context, items[k], k + 1 < items.length ? items[k + 1] : null),
    ]);
  }

  Widget _entry(BuildContext context, Bal x, Bal? prev) {
    final cs = Theme.of(context).colorScheme;
    final e = x.e;
    final u = nd(e['cur']) - nd(e['last']);
    final ld = sv(e['ldate']), rd = sv(e['rdate']);
    final title = ld.isNotEmpty ? '${dLabel(ld)} → ${dLabel(rd)}' : dLabel(rd);
    final span = ld.isNotEmpty ? '${parseD(rd).difference(parseD(ld)).inDays} ${tr('days')}' : '';
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
            IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() => _loadEntry(e))),
            IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss),
                onPressed: () async {
                  if (await confirmDelete(context)) {
                    (app.db['bijli'] as List).removeWhere((r) => (r as Map)['id'] == e['id']);
                    app.changed();
                    setState(() => _fresh(keepRate: rate.text));
                    if (mounted) toast(context, tr('deletedT'));
                  }
                }),
          ]),
          if (span.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(span, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          if (prev != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${tr('vsPrev')}: ${u - (nd(prev.e['cur']) - nd(prev.e['last'])) >= 0 ? '+' : ''}${num2(u - (nd(prev.e['cur']) - nd(prev.e['last'])))} ${tr('units')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          kvRow(context, '${num2(nd(e['cur']))} − ${num2(nd(e['last']))} = ${num2(u)} ${tr('units')} × ₹${num2(nd(e['rate']))}', inr(u * nd(e['rate']))),
          if (nd(e['adj']) != 0) kvRow(context, tr('adj').replaceAll(' (+/-)', ''), '${nd(e['adj']) > 0 ? '+' : ''}${inr(nd(e['adj']))}', vc: nd(e['adj']) > 0 ? Brand.miss : Brand.paid, top: true),
          kvRow(context, tr('total'), inr(x.amt), top: true),
          balanceRows(context, x.open, nd(e['paid']), x.close, paidDate: sv(e['date'])),
          if (nd(e['paid']) > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${e['mode'] == 'cash' ? tr('cash') : tr('online')}${e['mode'] != 'cash' && sv(e['utr']).isNotEmpty ? ' · UTR ${e['utr']}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
          if (sv(e['note']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${e['note']}”', style: TextStyle(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant))),
        ]));
  }
}
