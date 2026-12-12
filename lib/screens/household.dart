import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

const _cats = ['grocery', 'kitchen', 'cleaning', 'repair', 'appliance', 'other'];
const _shops = ['Zepto', 'Blinkit', 'Kirana', 'Mandi', 'Online', 'Other'];

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});
  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  // household item form
  final item = TextEditingController();
  final amt = TextEditingController();
  final note = TextEditingController();
  String cat = 'grocery', shop = 'Kirana', idate = todayS(), rem = '', gm = curM();
  String? billPath;
  int? editG;
  // refill form
  final rAmt = TextEditingController();
  final rNote = TextEditingController();
  String rDate = todayS();
  int? editR;
  final cycle = TextEditingController();

  @override
  void initState() {
    super.initState();
    cycle.text = '${ni(app.cyl['cycle']) <= 0 ? 44 : ni(app.cyl['cycle'])}';
  }

  Future<void> _pickBill() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final f = await File(x.path).copy('${dir.path}/bill_${DateTime.now().millisecondsSinceEpoch}.jpg');
      setState(() => billPath = f.path);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  void _resetItem() {
    item.clear();
    amt.clear();
    note.clear();
    cat = 'grocery';
    shop = 'Kirana';
    idate = todayS();
    rem = '';
    billPath = null;
    editG = null;
  }

  void _saveItem() {
    if (item.text.trim().isEmpty || amt.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = <String, dynamic>{
      'id': editG ?? DateTime.now().millisecondsSinceEpoch,
      'i': item.text.trim(),
      's': shop,
      'a': double.tryParse(amt.text) ?? 0,
      'd': idate,
      'bill': billPath,
      'cat': cat,
      'note': note.text.trim(),
      'rem': rem,
      'remDone': false,
    };
    final list = app.db['groc'] as List;
    final i = list.indexWhere((g) => (g as Map)['id'] == editG);
    if (editG != null && i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(() {
      gm = idate.substring(0, 7);
      _resetItem();
    });
  }

  void _editItem(Map<String, dynamic> g) {
    setState(() {
      editG = ni(g['id']);
      item.text = sv(g['i']);
      amt.text = num2(nd(g['a']));
      note.text = sv(g['note']);
      cat = _cats.contains(sv(g['cat'])) ? sv(g['cat']) : 'other';
      shop = _shops.contains(sv(g['s'])) ? sv(g['s']) : 'Other';
      idate = sv(g['d']).isEmpty ? todayS() : sv(g['d']);
      rem = sv(g['rem']);
      billPath = g['bill'] as String?;
    });
  }

  void _resetRefill() {
    rAmt.clear();
    rNote.clear();
    rDate = todayS();
    editR = null;
  }

  void _saveRefill() {
    if (rDate.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final row = <String, dynamic>{'id': editR ?? DateTime.now().millisecondsSinceEpoch, 'd': rDate, 'amt': double.tryParse(rAmt.text) ?? 0, 'note': rNote.text.trim()};
    final list = app.cyl['refills'] as List;
    final i = list.indexWhere((r) => (r as Map)['id'] == editR);
    if (editR != null && i >= 0) {
      list[i] = row;
    } else {
      list.add(row);
      app.cyl['booked'] = false;
    }
    app.cyl['last'] = app.cylLast;
    app.changed();
    toast(context, tr('saved'));
    setState(_resetRefill);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cyl = app.cyl;
    final cycleDays = ni(cyl['cycle']) <= 0 ? 44 : ni(cyl['cycle']);
    final lastS = app.cylLast;
    final refills = [...app.refills]..sort((a, b) => sv(b['d']).compareTo(sv(a['d'])));
    final dates = refills.map((r) => sv(r['d'])).toList()..sort();
    double? avg;
    if (dates.length >= 2) {
      var tot = 0;
      for (var i = 1; i < dates.length; i++) {
        tot += parseD(dates[i]).difference(parseD(dates[i - 1])).inDays;
      }
      avg = tot / (dates.length - 1);
    }
    final booked = cyl['booked'] == true;
    final nextDate = lastS.isEmpty ? '' : fmtD(parseD(lastS).add(Duration(days: cycleDays)));
    final left = nextDate.isEmpty ? 999 : dleft(nextDate);
    final since = lastS.isEmpty ? 0 : -dleft(lastS);

    final monthItems = app.L('groc').where((g) => sv(g['d']).startsWith(gm)).toList()..sort((a, b) => sv(b['d']).compareTo(sv(a['d'])));
    double gt = 0;
    for (final g in monthItems) {
      gt += nd(g['a']);
    }
    final typed = double.tryParse(amt.text) ?? 0;
    final remList = app.L('groc').where((g) => sv(g['rem']).isNotEmpty && g['remDone'] != true).toList()..sort((a, b) => sv(a['rem']).compareTo(sv(b['rem'])));

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('ghar'), sub: tr('gharSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'ghar'), child: Text(tr('export')))),
      if (remList.isNotEmpty)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('hhReminders')),
              for (final g in remList)
                Row(children: [
                  Icon(Icons.notifications_active_rounded, size: 18, color: dleft(sv(g['rem'])) < 0 ? Brand.miss : Brand.gold),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${sv(g['i'])} · ${dLabel(sv(g['rem']))}')),
                  TextButton(onPressed: () {
                    g['remDone'] = true;
                    app.changed();
                    setState(() {});
                  }, child: Text(tr('done'))),
                ]),
            ])),
      // ---------------- gas cylinder
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('cylStatus')),
            if (lastS.isEmpty)
              Text(tr('noRefill'), style: TextStyle(color: cs.onSurfaceVariant))
            else ...[
              if (!booked && left <= 5)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: (left < 0 ? Brand.miss : Brand.gold).withOpacity(.16), borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Icon(Icons.notifications_active_rounded, color: left < 0 ? Brand.miss : Brand.gold),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${left < 0 ? tr('cylOver') : tr('cylSoon')} · ${left < 0 ? -left : left} ${tr('days')}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  ]),
                ),
              kvRow(context, tr('lastRefill'), dLabel(lastS)),
              kvRow(context, tr('cylNextOn'), dLabel(nextDate), top: true),
              kvRow(context, tr('nextRefill'), '${left < 0 ? 0 : left} ${tr('daysAfter')}', top: true),
              kvRow(context, tr('booking'), booked ? tr('booked') : tr('notBooked'), vc: booked ? Brand.paid : Brand.miss, top: true),
              const SizedBox(height: 8),
              progressBar(since / cycleDays),
              gap,
            ],
            field(cycle, tr('cylAvgQ'), type: TextInputType.number, onChanged: (v) {
              cyl['cycle'] = int.tryParse(v) ?? 44;
              app.changed();
              setState(() {});
            }),
            if (avg != null)
              Row(children: [
                Expanded(child: Text('${tr('cylAvgHist')}: ${avg.round()} ${tr('days')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
                TextButton(onPressed: () {
                  cyl['cycle'] = avg!.round();
                  cycle.text = '${avg.round()}';
                  app.changed();
                  setState(() {});
                }, child: Text(tr('useAvg'))),
              ]),
            if (lastS.isNotEmpty) ...[
              gap,
              SizedBox(
                  width: double.infinity,
                  child: booked
                      ? OutlinedButton(onPressed: () {
                          cyl['booked'] = false;
                          app.changed();
                          setState(() {});
                        }, child: Text('${tr('booked')} ✓'))
                      : FilledButton(onPressed: () {
                          cyl['booked'] = true;
                          app.changed();
                          setState(() {});
                        }, child: Text(tr('markBooked')))),
            ],
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editR == null ? tr('refillAdd') : tr('editEntry')),
            row2(DateField(label: tr('refillDate'), value: rDate, onChanged: (v) => setState(() => rDate = v)), field(rAmt, tr('amountL'), type: numType)),
            gap,
            field(rNote, tr('note')),
            gap,
            Row(children: [
              if (editR != null) ...[OutlinedButton(onPressed: () => setState(_resetRefill), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _saveRefill, child: Text(editR == null ? tr('add') : tr('update')))),
            ]),
            if (refills.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(tr('refillRecords'), style: const TextStyle(fontWeight: FontWeight.w800)),
              for (final r in refills)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(dLabel(sv(r['d'])), style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (nd(r['amt']) > 0 || sv(r['note']).isNotEmpty) Text('${nd(r['amt']) > 0 ? inr(nd(r['amt'])) : ''}${nd(r['amt']) > 0 && sv(r['note']).isNotEmpty ? ' · ' : ''}${sv(r['note'])}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ])),
                    IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                          editR = ni(r['id']);
                          rDate = sv(r['d']);
                          rAmt.text = nd(r['amt']) > 0 ? num2(nd(r['amt'])) : '';
                          rNote.text = sv(r['note']);
                        })),
                    IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                      if (await confirmDelete(context)) {
                        (cyl['refills'] as List).removeWhere((x) => (x as Map)['id'] == r['id']);
                        cyl['last'] = app.cylLast;
                        app.changed();
                        setState(_resetRefill);
                      }
                    }),
                  ]),
                ),
            ],
          ])),
      // ---------------- household record
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Row(children: [
          Expanded(child: Text(tr('hhRecord'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          SizedBox(width: 170, child: MonthDropdown(label: tr('month'), value: gm, onChanged: (v) => setState(() => gm = v))),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Align(alignment: Alignment.centerRight, child: Text('${tr('total')}: ${inr(gt)}', style: const TextStyle(fontWeight: FontWeight.w800)))),
      card(context,
          child: monthItems.isEmpty
              ? Text(tr('nothing'))
              : Column(children: [
                  for (var i = 0; i < monthItems.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant))),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(sv(monthItems[i]['i']), style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${tr('cat_${_cats.contains(sv(monthItems[i]['cat'])) ? sv(monthItems[i]['cat']) : 'other'}')}${sv(monthItems[i]['s']).isEmpty ? '' : ' · ${monthItems[i]['s']}'} · ${dLabel(sv(monthItems[i]['d']))}${sv(monthItems[i]['rem']).isNotEmpty && monthItems[i]['remDone'] != true ? ' · 🔔 ${dLabel(sv(monthItems[i]['rem']))}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          if (sv(monthItems[i]['note']).isNotEmpty) Text('“${monthItems[i]['note']}”', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: cs.onSurfaceVariant)),
                        ])),
                        if (monthItems[i]['bill'] != null)
                          IconButton(
                              icon: const Icon(Icons.receipt_long, size: 20),
                              onPressed: () => showDialog(context: context, builder: (_) => Dialog(child: Image.file(File(sv(monthItems[i]['bill'])), errorBuilder: (c, e, s) => Padding(padding: const EdgeInsets.all(24), child: Text(tr('nothing'))))))),
                        Text(inr(nd(monthItems[i]['a'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _editItem(monthItems[i])),
                        IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                          if (await confirmDelete(context)) {
                            (app.db['groc'] as List).removeWhere((g) => (g as Map)['id'] == monthItems[i]['id']);
                            app.changed();
                            setState(_resetItem);
                          }
                        }),
                      ]),
                    ),
                ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editG == null ? tr('hhAdd') : tr('editEntry')),
            row2(field(item, tr('item'), onChanged: (_) => setState(() {})), field(amt, tr('amountL'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(
                DropdownButtonFormField<String>(isExpanded: true, value: cat, decoration: InputDecoration(labelText: tr('category')), items: [for (final c in _cats) DropdownMenuItem(value: c, child: Text(tr('cat_$c')))], onChanged: (v) => setState(() => cat = v ?? cat)),
                DropdownButtonFormField<String>(isExpanded: true, value: shop, decoration: InputDecoration(labelText: tr('shop')), items: [for (final s in _shops) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => setState(() => shop = v ?? shop))),
            gap,
            row2(DateField(label: tr('date'), value: idate, onChanged: (v) => setState(() => idate = v)), DateField(label: tr('remindOn'), value: rem, onChanged: (v) => setState(() => rem = v))),
            const SizedBox(height: 4),
            Text(tr('remHelp'), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            gap,
            field(note, tr('note')),
            gap,
            OutlinedButton.icon(onPressed: _pickBill, icon: Icon(billPath == null ? Icons.upload_file : Icons.check_circle), label: Text(billPath == null ? tr('uploadBill') : tr('billAttached'))),
            if (typed > 0 && editG == null) ...[
              gap,
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primaryContainer.withOpacity(.45), borderRadius: BorderRadius.circular(14)),
                child: Text('${tr('monthTotalAfter')}: ${inr(gt)} + ${inr(typed)} = ${inr(gt + typed)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
            gap,
            Row(children: [
              if (editG != null) ...[OutlinedButton(onPressed: () => setState(_resetItem), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _saveItem, child: Text(editG == null ? tr('add') : tr('update')))),
            ]),
          ])),
    ]);
  }
}
