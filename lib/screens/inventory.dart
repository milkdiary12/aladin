import 'package:flutter/material.dart';
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';

const _units = ['pcs', 'kg', 'g', 'L', 'ml', 'pack'];
const _icats = ['grocery', 'kitchen', 'cleaning', 'other'];
const _prios = ['high', 'normal', 'low'];

/// Shopping list and inventory in one place. A purchase adds one expense and optionally updates stock.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String tab = 'shop';
  // shopping form
  final sName = TextEditingController(), sQty = TextEditingController(text: '1'), sEst = TextEditingController();
  String sUnit = 'pcs', sPrio = 'normal';
  int? editS;
  // inventory form
  final iName = TextEditingController(), iQty = TextEditingController(), iMin = TextEditingController();
  String iUnit = 'pcs', iCat = 'grocery';
  int? editI;
  final open = <int>{};

  void _resetS() {
    sName.clear();
    sQty.text = '1';
    sEst.clear();
    sUnit = 'pcs';
    sPrio = 'normal';
    editS = null;
  }

  void _resetI() {
    iName.clear();
    iQty.clear();
    iMin.clear();
    iUnit = 'pcs';
    iCat = 'grocery';
    editI = null;
  }

  void _saveShop() {
    if (sName.text.trim().isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final list = app.db['shop'] as List;
    final i = list.indexWhere((x) => (x as Map)['id'] == editS);
    final row = <String, dynamic>{
      'id': editS ?? DateTime.now().millisecondsSinceEpoch,
      'name': sName.text.trim(),
      'qty': double.tryParse(sQty.text) ?? 1,
      'unit': sUnit,
      'est': double.tryParse(sEst.text) ?? 0,
      'prio': sPrio,
      'done': false,
    };
    if (editS != null && i >= 0) {
      row['invId'] = (list[i] as Map)['invId'];
      list[i] = row;
    } else {
      list.add(row);
    }
    app.changed();
    setState(_resetS);
  }

  void _addSuggested(Map<String, dynamic> inv) {
    final need = nd(inv['min']) * 2 - nd(inv['qty']);
    (app.db['shop'] as List).add({'id': DateTime.now().millisecondsSinceEpoch, 'name': sv(inv['name']), 'qty': need > 0 ? need : 1.0, 'unit': sv(inv['unit']), 'est': nd(inv['price']) * (need > 0 ? need : 1), 'prio': 'high', 'done': false, 'invId': inv['id']});
    app.changed();
    setState(() {});
  }

  Future<void> _buy(Map<String, dynamic> s) async {
    final amt = TextEditingController(text: nd(s['est']) > 0 ? num2(nd(s['est'])) : '');
    var date = todayS();
    var stock = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('${tr('bought')}: ${sv(s['name'])}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            field(amt, tr('amountL'), type: numType),
            const SizedBox(height: 10),
            DateField(label: tr('date'), value: date, onChanged: (v) => set(() => date = v)),
            CheckboxListTile(contentPadding: EdgeInsets.zero, dense: true, value: stock, onChanged: (v) => set(() => stock = v ?? true), title: Text(tr('updateStock'))),
            Text(tr('oneExpense'), style: const TextStyle(fontSize: 12)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('save')))],
        ),
      ),
    );
    if (ok == true) {
      final done = app.buyShopItem(s, double.tryParse(amt.text) ?? 0, date, stock);
      if (mounted) {
        toast(context, done ? tr('saved') : tr('alreadyBought'));
        setState(() {});
      }
    }
  }

  void _saveInv() {
    if (iName.text.trim().isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final list = app.db['inv'] as List;
    final i = list.indexWhere((x) => (x as Map)['id'] == editI);
    if (editI != null && i >= 0) {
      final m = list[i] as Map<String, dynamic>;
      final newQty = double.tryParse(iQty.text) ?? 0;
      if (newQty != nd(m['qty'])) (m['log'] as List).add({'d': todayS(), 'delta': newQty - nd(m['qty']), 'why': 'edit'});
      m['name'] = iName.text.trim();
      m['cat'] = iCat;
      m['qty'] = newQty;
      m['unit'] = iUnit;
      m['min'] = double.tryParse(iMin.text) ?? 0;
    } else {
      final q = double.tryParse(iQty.text) ?? 0;
      list.add({'id': DateTime.now().millisecondsSinceEpoch, 'name': iName.text.trim(), 'cat': iCat, 'qty': q, 'unit': iUnit, 'min': double.tryParse(iMin.text) ?? 0, 'price': 0.0, 'last': '', 'log': <dynamic>[if (q > 0) {'d': todayS(), 'delta': q, 'why': 'start'}]});
    }
    app.changed();
    setState(_resetI);
  }

  Future<void> _use(Map<String, dynamic> inv) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr('useStock')}: ${sv(inv['name'])}'),
        content: field(c, '${tr('qtyUsed')} (${sv(inv['unit'])})', type: numType),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('save')))],
      ),
    );
    if (ok == true) {
      final u = double.tryParse(c.text) ?? 0;
      if (u <= 0) return;
      inv['qty'] = (nd(inv['qty']) - u) < 0 ? 0.0 : nd(inv['qty']) - u;
      (inv['log'] as List).add({'d': todayS(), 'delta': -u, 'why': 'use'});
      app.changed();
      setState(() {});
    }
  }

  String _status(Map<String, dynamic> i) => nd(i['qty']) <= 0 ? 'out' : (nd(i['min']) > 0 && nd(i['qty']) <= nd(i['min'])) ? 'low' : 'ok';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('invShop'), sub: '${app.pendingShopping} ${tr('hOpen')} · ${app.lowStock.length} ${tr('lowStock')}'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [ButtonSegment(value: 'shop', label: Text(tr('shopList'))), ButtonSegment(value: 'inv', label: Text(tr('inventory')))],
            selected: {tab},
            onSelectionChanged: (s) => setState(() => tab = s.first),
          ),
        ),
      ),
      if (tab == 'shop') ..._shopTab(context, cs) else ..._invTab(context, cs),
    ]);
  }

  List<Widget> _shopTab(BuildContext context, ColorScheme cs) {
    final low = app.lowStock;
    final shop = app.L('shop');
    final pend = shop.where((s) => s['done'] != true).toList()..sort((a, b) => _prios.indexOf(sv(a['prio'])).compareTo(_prios.indexOf(sv(b['prio']))));
    final hist = shop.where((s) => s['done'] == true).toList()..sort((a, b) => sv(b['doneDate']).compareTo(sv(a['doneDate'])));
    double est = 0;
    for (final s in pend) {
      est += nd(s['est']);
    }
    return [
      if (low.isNotEmpty)
        card(context,
            color: Brand.goldSoft.withOpacity(.6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('lowSuggest')),
              for (final i in low)
                Row(children: [
                  Expanded(child: Text('${sv(i['name'])} · ${num2(nd(i['qty']))} ${sv(i['unit'])}')),
                  TextButton(onPressed: () => _addSuggested(i), child: Text(tr('addToList'))),
                ]),
            ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editS == null ? tr('addShopItem') : tr('editEntry')),
            field(sName, tr('item')),
            gap,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: field(sQty, tr('qty'), type: numType)),
              const SizedBox(width: 10),
              Expanded(child: DropdownButtonFormField<String>(isExpanded: true, value: sUnit, decoration: InputDecoration(labelText: tr('unit')), items: [for (final u in _units) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => sUnit = v ?? sUnit))),
            ]),
            gap,
            row2(field(sEst, tr('estPrice'), type: numType), DropdownButtonFormField<String>(isExpanded: true, value: sPrio, decoration: InputDecoration(labelText: tr('priority')), items: [for (final p in _prios) DropdownMenuItem(value: p, child: Text(tr('prio_$p')))], onChanged: (v) => setState(() => sPrio = v ?? sPrio))),
            gap,
            Row(children: [
              if (editS != null) ...[OutlinedButton(onPressed: () => setState(_resetS), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _saveShop, child: Text(editS == null ? tr('add') : tr('update')))),
            ]),
          ])),
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Row(children: [Expanded(child: Text(tr('shopList'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))), Text('${tr('estTotal')}: ${inr(est)}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
      if (pend.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final s in pend)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sv(s['name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${num2(nd(s['qty']))} ${sv(s['unit'])}${nd(s['est']) > 0 ? ' · ${inr(nd(s['est']))}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
              ),
              tagChip(tr('prio_${sv(s['prio']).isEmpty ? 'normal' : sv(s['prio'])}'), sv(s['prio']) == 'high' ? 'missed' : sv(s['prio']) == 'low' ? 'upcoming' : 'gold'),
              IconButton(icon: const Icon(Icons.check_circle_outline, color: Brand.paid), tooltip: tr('bought'), onPressed: () => _buy(s)),
              IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                    editS = ni(s['id']);
                    sName.text = sv(s['name']);
                    sQty.text = num2(nd(s['qty']));
                    sEst.text = nd(s['est']) > 0 ? num2(nd(s['est'])) : '';
                    sUnit = _units.contains(sv(s['unit'])) ? sv(s['unit']) : 'pcs';
                    sPrio = _prios.contains(sv(s['prio'])) ? sv(s['prio']) : 'normal';
                  })),
              IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                if (await confirmDelete(context)) {
                  (app.db['shop'] as List).removeWhere((x) => identical(x, s));
                  app.changed();
                  setState(_resetS);
                }
              }),
            ])),
      if (hist.isNotEmpty) ...[
        sectionRow(context, tr('shopHistory')),
        card(context,
            child: Column(children: [
              for (final s in hist.take(15))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Text('${sv(s['name'])} · ${num2(nd(s['qty']))} ${sv(s['unit'])}')),
                    Text('${dLabel(sv(s['doneDate']))} · ${inr(nd(s['paidAmt']))}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 18), onPressed: () async {
                      // only the list entry goes; the expense and stock changes stay as history
                      if (await confirmDelete(context)) {
                        (app.db['shop'] as List).removeWhere((x) => identical(x, s));
                        app.changed();
                        setState(() {});
                      }
                    }),
                  ]),
                ),
            ])),
      ],
    ];
  }

  List<Widget> _invTab(BuildContext context, ColorScheme cs) {
    final inv = [...app.L('inv')]..sort((a, b) => sv(a['name']).toLowerCase().compareTo(sv(b['name']).toLowerCase()));
    return [
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editI == null ? tr('addInvItem') : tr('editEntry')),
            field(iName, tr('item')),
            gap,
            row2(DropdownButtonFormField<String>(isExpanded: true, value: iCat, decoration: InputDecoration(labelText: tr('category')), items: [for (final c in _icats) DropdownMenuItem(value: c, child: Text(tr('cat_$c')))], onChanged: (v) => setState(() => iCat = v ?? iCat)), DropdownButtonFormField<String>(isExpanded: true, value: iUnit, decoration: InputDecoration(labelText: tr('unit')), items: [for (final u in _units) DropdownMenuItem(value: u, child: Text(u))], onChanged: (v) => setState(() => iUnit = v ?? iUnit))),
            gap,
            row2(field(iQty, tr('curQty'), type: numType), field(iMin, tr('minStock'), type: numType)),
            gap,
            Row(children: [
              if (editI != null) ...[OutlinedButton(onPressed: () => setState(_resetI), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _saveInv, child: Text(editI == null ? tr('add') : tr('update')))),
            ]),
          ])),
      if (inv.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final i in inv)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(sv(i['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                tagChip(tr('stock_${_status(i)}'), _status(i) == 'ok' ? 'paid' : _status(i) == 'low' ? 'gold' : 'missed'),
              ]),
              kvRow(context, '${tr('cat_${_icats.contains(sv(i['cat'])) ? sv(i['cat']) : 'other'}')}${sv(i['last']).isEmpty ? '' : ' · ${tr('lastBuy')} ${dLabel(sv(i['last']))}'}', '${num2(nd(i['qty']))} ${sv(i['unit'])}'),
              if (nd(i['min']) > 0) kvRow(context, tr('minStock'), '${num2(nd(i['min']))} ${sv(i['unit'])}', top: true),
              if (nd(i['price']) > 0) kvRow(context, tr('unitPrice'), '${inr(nd(i['price']))} / ${sv(i['unit'])}', top: true),
              if (open.contains(ni(i['id']))) ...[
                const SizedBox(height: 6),
                Text(tr('consumption'), style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final l in ((i['log'] as List?) ?? []).reversed.take(8).cast<Map>())
                  Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [Expanded(child: Text('${dLabel(sv(l['d']))} · ${tr('log_${l['why']}')}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))), Text('${nd(l['delta']) > 0 ? '+' : ''}${num2(nd(l['delta']))}', style: TextStyle(fontWeight: FontWeight.w700, color: nd(l['delta']) > 0 ? Brand.paid : Brand.miss))])),
              ],
              Row(children: [
                TextButton(onPressed: () => setState(() => open.contains(ni(i['id'])) ? open.remove(ni(i['id'])) : open.add(ni(i['id']))), child: Text(open.contains(ni(i['id'])) ? tr('hide') : tr('details'))),
                TextButton(onPressed: () => _use(i), child: Text(tr('useStock'))),
                const Spacer(),
                IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                      editI = ni(i['id']);
                      iName.text = sv(i['name']);
                      iQty.text = num2(nd(i['qty']));
                      iMin.text = nd(i['min']) > 0 ? num2(nd(i['min'])) : '';
                      iUnit = _units.contains(sv(i['unit'])) ? sv(i['unit']) : 'pcs';
                      iCat = _icats.contains(sv(i['cat'])) ? sv(i['cat']) : 'other';
                    })),
                IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                  if (await confirmDelete(context)) {
                    (app.db['inv'] as List).removeWhere((x) => identical(x, i));
                    app.changed();
                    setState(_resetI);
                  }
                }),
              ]),
            ])),
    ];
  }
}
