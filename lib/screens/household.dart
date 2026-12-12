import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});
  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final item = TextEditingController();
  final amt = TextEditingController();
  final mxN = TextEditingController();
  final mxA = TextEditingController();
  final cycle = TextEditingController();
  final payNote = TextEditingController();
  String shop = 'Zepto';
  String gm = curM();
  String? billPath;
  static const shops = ['Zepto', 'Blinkit', 'Kirana', 'Mandi', 'Other'];

  @override
  void initState() {
    super.initState();
    cycle.text = '${ni(app.cyl['cycle'])}';
    payNote.text = sv(app.cyl['pay']);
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

  void _addGrocery() {
    if (item.text.trim().isEmpty || amt.text.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    (app.db['groc'] as List).add({'i': item.text.trim(), 's': shop, 'a': double.tryParse(amt.text) ?? 0, 'd': gm == curM() ? todayS() : '$gm-01', 'bill': billPath});
    item.clear();
    amt.clear();
    billPath = null;
    shop = shops.first;
    app.changed();
    toast(context, tr('added'));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cyl = app.cyl;
    final cycleDays = ni(cyl['cycle']) <= 0 ? 44 : ni(cyl['cycle']);
    final lastS = sv(cyl['last']).isEmpty ? todayS() : sv(cyl['last']);
    final nextDate = fmtD(parseD(lastS).add(Duration(days: cycleDays)));
    final left = dleft(nextDate);
    final since = -dleft(lastS);
    cyl['hist'] ??= <dynamic>[];
    final hist = (cyl['hist'] as List).map((e) => e.toString()).toList();
    final sortedHist = [...hist]..sort();
    double? avg0;
    if (sortedHist.length >= 2) {
      var tot = 0;
      for (var i = 1; i < sortedHist.length; i++) {
        tot += parseD(sortedHist[i]).difference(parseD(sortedHist[i - 1])).inDays;
      }
      avg0 = tot / (sortedHist.length - 1);
    }
    final double? avg = avg0;
    final groc = app.L('groc').where((g) => sv(g['d']).startsWith(gm)).toList();
    final more = app.L('more');
    double gt = 0;
    for (final g in groc) {
      gt += nd(g['a']);
    }
    final booked = cyl['booked'] == true;

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('ghar'), sub: tr('gharSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'ghar'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('cylinder')),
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
            DateField(label: tr('lastRefill'), value: lastS, onChanged: (v) {
              cyl['last'] = v;
              app.changed();
              setState(() {});
            }),
            gap,
            field(cycle, tr('cylAvgQ'), type: TextInputType.number, onChanged: (v) {
              cyl['cycle'] = int.tryParse(v) ?? 44;
              app.changed();
              setState(() {});
            }),
            if (avg != null)
              Row(children: [
                Expanded(child: Text('${tr('cylAvgHist')}: ${avg.round()} ${tr('days')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
                TextButton(onPressed: () {
                  final av = avg!.round();
                  cyl['cycle'] = av;
                  cycle.text = '$av';
                  app.changed();
                  setState(() {});
                }, child: Text(tr('useAvg'))),
              ]),
            const SizedBox(height: 6),
            kvRow(context, tr('cylNextOn'), dLabel(nextDate)),
            kvRow(context, tr('nextRefill'), '${left < 0 ? 0 : left} ${tr('daysAfter')}', top: true),
            kvRow(context, tr('booking'), booked ? tr('booked') : tr('notBooked'), vc: booked ? Brand.paid : Brand.miss, top: true),
            const SizedBox(height: 8),
            progressBar(since / cycleDays),
            gap,
            field(payNote, tr('payNote'), onChanged: (v) {
              cyl['pay'] = v;
              app.changed();
            }),
            gap,
            Row(children: [
              Expanded(child: FilledButton(onPressed: booked ? null : () {
                    cyl['booked'] = true;
                    app.changed();
                    setState(() {});
                  }, child: Text(tr('markBooked')))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (d == null) return;
                final ds = fmtD(d);
                if (!hist.contains(ds)) (cyl['hist'] as List).add(ds);
                cyl['booked'] = false;
                cyl['last'] = ds;
                app.changed();
                setState(() {});
              }, child: Text(tr('refillDone'))),
            ]),
            if (sortedHist.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(tr('refillHist'), style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final h in sortedHist.reversed)
                Row(children: [
                  Expanded(child: Text(dLabel(h))),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                    if (await confirmDelete(context)) {
                      (cyl['hist'] as List).remove(h);
                      app.changed();
                      setState(() {});
                    }
                  }),
                ]),
            ],
          ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Row(children: [
          Expanded(child: Text(tr('grocery'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          SizedBox(width: 170, child: MonthDropdown(label: tr('month'), value: gm, onChanged: (v) => setState(() => gm = v))),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Align(alignment: Alignment.centerRight, child: Text('${tr('total')}: ${inr(gt)}', style: const TextStyle(fontWeight: FontWeight.w800)))),
      card(context,
          child: groc.isEmpty
              ? Text(tr('nothing'))
              : Column(children: [
                  for (var i = 0; i < groc.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: i == 0 ? null : BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant))),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(sv(groc[i]['i']), style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${groc[i]['s']} · ${dLabel(sv(groc[i]['d']))}${groc[i]['bill'] != null ? ' · ${tr('billAttached')}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ])),
                        if (groc[i]['bill'] != null)
                          IconButton(
                              icon: const Icon(Icons.receipt_long, size: 20),
                              onPressed: () => showDialog(context: context, builder: (_) => Dialog(child: Image.file(File(sv(groc[i]['bill'])), errorBuilder: (c, e, s) => Padding(padding: const EdgeInsets.all(24), child: Text(tr('nothing'))))))),
                        Text(inr(nd(groc[i]['a'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                          if (await confirmDelete(context)) {
                            (app.db['groc'] as List).removeWhere((g) => identical(g, groc[i]));
                            app.changed();
                            setState(() {});
                          }
                        }),
                      ]),
                    ),
                ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addGrocery')),
            row2(field(item, tr('item'), onChanged: (_) => setState(() {})), field(amt, tr('amountL'), type: numType, onChanged: (_) => setState(() {}))),
            gap,
            row2(
                DropdownButtonFormField<String>(isExpanded: true, value: shop, decoration: InputDecoration(labelText: tr('shop')), items: [for (final s in shops) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => setState(() => shop = v ?? shop)),
                OutlinedButton.icon(onPressed: _pickBill, icon: Icon(billPath == null ? Icons.upload_file : Icons.check_circle), label: Text(billPath == null ? tr('uploadBill') : tr('billAttached')))),
            if (amt.text.isNotEmpty) ...[
              gap,
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primaryContainer.withOpacity(.45), borderRadius: BorderRadius.circular(14)),
                child: Text('${tr('total')} ${mLabel(gm)}: ${inr(gt)} + ${inr(double.tryParse(amt.text) ?? 0)} = ${inr(gt + (double.tryParse(amt.text) ?? 0))}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _addGrocery, child: Text(tr('add')))),
          ])),
      sectionRow(context, tr('moreExp')),
      card(context,
          child: Column(children: [
            for (var i = 0; i < more.length; i++)
              Row(children: [
                Expanded(child: Text(sv(more[i]['n']))),
                Text(inr(nd(more[i]['a'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                  if (await confirmDelete(context)) {
                    (app.db['more'] as List).removeAt(i);
                    app.changed();
                    setState(() {});
                  }
                }),
              ]),
            gap,
            row2(field(mxN, tr('name')), field(mxA, tr('amountL'), type: numType)),
            gap,
            SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () {
              if (mxN.text.trim().isEmpty || mxA.text.isEmpty) {
                toast(context, tr('fillAll'));
                return;
              }
              (app.db['more'] as List).add({'n': mxN.text.trim(), 'a': double.tryParse(mxA.text) ?? 0});
              mxN.clear();
              mxA.clear();
              app.changed();
              setState(() {});
            }, child: Text(tr('add')))),
          ])),
    ]);
  }
}
