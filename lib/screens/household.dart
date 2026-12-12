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
    (app.db['groc'] as List).add({'i': item.text.trim(), 's': shop, 'a': double.tryParse(amt.text) ?? 0, 'd': todayS(), 'bill': billPath});
    item.clear();
    amt.clear();
    billPath = null;
    app.changed();
    toast(context, tr('added'));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cyl = app.cyl;
    final since = -dleft(sv(cyl['last']));
    final left = (ni(cyl['cycle']) - since).clamp(0, 9999);
    final cm = curM();
    final groc = app.L('groc').where((g) => sv(g['d']).startsWith(cm)).toList();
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
            kvRow(context, tr('lastRefill'), dLabel(sv(cyl['last']))),
            kvRow(context, tr('nextRefill'), '$left ${tr('daysAfter')}', top: true),
            kvRow(context, tr('booking'), booked ? tr('booked') : tr('notBooked'), vc: booked ? Brand.paid : Brand.miss, top: true),
            const SizedBox(height: 8),
            progressBar(ni(cyl['cycle']) == 0 ? 0 : since / ni(cyl['cycle'])),
            gap,
            row2(field(cycle, tr('cylCycle'), type: TextInputType.number, onChanged: (v) {
              cyl['cycle'] = int.tryParse(v) ?? 44;
              app.changed();
            }), field(payNote, tr('payNote'), onChanged: (v) {
              cyl['pay'] = v;
              app.changed();
            })),
            gap,
            Row(children: [
              Expanded(child: FilledButton(onPressed: booked ? null : () {
                    cyl['booked'] = true;
                    app.changed();
                    setState(() {});
                  }, child: Text(tr('markBooked')))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () {
                cyl['booked'] = false;
                cyl['last'] = todayS();
                app.changed();
                setState(() {});
              }, child: Text(tr('refillDone'))),
            ]),
          ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Row(children: [
          Expanded(child: Text('${tr('grocery')} · ${mLabel(cm)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          Text(inr(gt), style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      ),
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
                        IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                          (app.db['groc'] as List).removeWhere((g) => identical(g, groc[i]));
                          app.changed();
                          setState(() {});
                        }),
                      ]),
                    ),
                ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addGrocery')),
            row2(field(item, tr('item')), field(amt, tr('amountL'), type: numType)),
            gap,
            row2(
                DropdownButtonFormField<String>(value: shop, decoration: InputDecoration(labelText: tr('shop')), items: [for (final s in shops) DropdownMenuItem(value: s, child: Text(s))], onChanged: (v) => setState(() => shop = v ?? shop)),
                OutlinedButton.icon(onPressed: _pickBill, icon: Icon(billPath == null ? Icons.upload_file : Icons.check_circle), label: Text(billPath == null ? tr('uploadBill') : tr('billAttached')))),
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
                IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                  (app.db['more'] as List).removeAt(i);
                  app.changed();
                  setState(() {});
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
