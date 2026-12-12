import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

class MilkScreen extends StatefulWidget {
  const MilkScreen({super.key});
  @override
  State<MilkScreen> createState() => _MilkScreenState();
}

class _MilkScreenState extends State<MilkScreen> {
  String mk = curM();
  final sel = <int>{};
  double pick = 1;
  final bulk = TextEditingController();
  final custom = TextEditingController();
  final price = TextEditingController(text: '60');
  final payAmt = TextEditingController();
  final utr = TextEditingController();
  final note = TextEditingController();
  String payDate = '';
  String mode = 'online';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final s = app.milkMonth(mk);
    price.text = s == null ? num2(_lastPrice()) : num2(nd(s['price']));
    payAmt.text = s == null || nd(s['paid']) == 0 ? '' : num2(nd(s['paid']));
    payDate = s == null ? '' : sv(s['date']);
    mode = s == null ? 'online' : sv(s['mode']);
    utr.text = s == null ? '' : sv(s['utr']);
    note.text = s == null ? '' : sv(s['note']);
  }

  double _lastPrice() {
    final keys = app.milkAll.keys.toList()..sort();
    for (final k in keys.reversed) {
      if (k.compareTo(mk) <= 0) return nd((app.milkAll[k] as Map<String, dynamic>)['price']);
    }
    return 60;
  }

  void _move(String k) => setState(() {
        mk = k;
        sel.clear();
        _load();
      });

  Map<String, dynamic> _m() => app.ensureMilk(mk, double.tryParse(price.text) ?? 60);

  void _selectRanges() {
    final dim = daysIn(mk);
    for (final part in bulk.text.split(',')) {
      final m = RegExp(r'^\s*(\d+)\s*(?:-\s*(\d+))?\s*$').firstMatch(part);
      if (m == null) continue;
      var a = int.parse(m.group(1)!);
      var b = m.group(2) == null ? a : int.parse(m.group(2)!);
      if (a > b) {
        final t = a;
        a = b;
        b = t;
      }
      for (var d = a < 1 ? 1 : a; d <= (b > dim ? dim : b); d++) {
        sel.add(d);
      }
    }
    setState(() {});
  }

  void _mark(double litres) {
    if (sel.isEmpty) {
      toast(context, tr('tapDays'));
      return;
    }
    final s = _m();
    s['price'] = double.tryParse(price.text) ?? nd(s['price']);
    final d = s['d'] as Map<String, dynamic>;
    for (final x in sel) {
      d['$x'] = litres;
    }
    toast(context, '${sel.length} ${tr('marked')}: ${num2(litres)} L');
    sel.clear();
    app.changed();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = app.milkMonth(mk);
    final dmap = s == null ? <String, dynamic>{} : s['d'] as Map<String, dynamic>;
    final p = mk.split('-');
    final first = DateTime(int.parse(p[0]), int.parse(p[1]), 1).weekday % 7; // Sunday = 0
    final dim = daysIn(mk);
    final c = app.milkChain(mk);
    final wd = gLang == 'hi' ? ['र', 'सो', 'मं', 'बु', 'गु', 'शु', 'श'] : ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final todayN = mk == curM() ? DateTime.now().day : -1;

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('milk'), sub: '${tr('milkman')}: ${app.svcName('milk')}', trailing: OutlinedButton(onPressed: () => showExport(context, 'milk'), child: Text(tr('export')))),
      card(context,
          child: Column(children: [
            Row(children: [
              IconButton.filledTonal(onPressed: () => _move(addM(mk, -1)), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text(mLabel(mk), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              IconButton.filledTonal(onPressed: () => _move(addM(mk, 1)), icon: const Icon(Icons.chevron_right)),
            ]),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: [
                for (final w in wd) Center(child: Text(w, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant))),
                for (var i = 0; i < first; i++) const SizedBox(),
                for (var d = 1; d <= dim; d++) _dayCell(context, d, dmap['$d'], d == todayN),
              ],
            ),
            const SizedBox(height: 8),
            Row(children: [
              TextButton(onPressed: () => _move(curM()), child: Text(tr('thisMonth'))),
              Expanded(child: Text(sel.isEmpty ? tr('tapDays') : '${sel.length} ${tr('daysSel')}', textAlign: TextAlign.right, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
            ]),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('bulkMark')),
            Text(tr('bulkHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: field(bulk, '3-6, 9-12', type: TextInputType.text)),
              const SizedBox(width: 8),
              FilledButton.tonal(onPressed: _selectRanges, child: Text(tr('select'))),
            ]),
            Wrap(spacing: 6, children: [
              ActionChip(label: Text(tr('allDays')), onPressed: () => setState(() {
                    for (var d = 1; d <= dim; d++) {
                      sel.add(d);
                    }
                  })),
              ActionChip(label: Text(tr('clear')), onPressed: () => setState(sel.clear)),
            ]),
            const SizedBox(height: 12),
            Text(tr('litres'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              for (final l in const [0.5, 1.0, 1.5, 2.0]) ChoiceChip(label: Text('${num2(l)} L'), selected: pick == l && custom.text.isEmpty, onSelected: (_) => setState(() {
                    pick = l;
                    custom.clear();
                  })),
            ]),
            gap,
            row2(field(custom, tr('customL'), type: numType, onChanged: (_) => setState(() {})), field(price, tr('rateL'), type: numType, onChanged: (v) {
              _m()['price'] = double.tryParse(v) ?? 0;
              app.changed();
              setState(() {});
            })),
            gap,
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => _mark(custom.text.isNotEmpty ? (double.tryParse(custom.text) ?? pick) : pick), child: Text(tr('markSel')))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () => _mark(0), child: Text(tr('noMilk'))),
            ]),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle('${mLabel(mk)} · ${tr('bill')}'),
            kvRow(context, '${c.days} ${tr('days')} · ${num2(c.litres)} L × ₹${num2(c.price)}', inr(c.amt)),
            balanceRows(context, c.open, c.paid, c.close),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('payment')),
            row2(
                field(payAmt, tr('paidAmt'), type: numType, onChanged: (v) {
                  _m()['paid'] = double.tryParse(v) ?? 0;
                  app.changed();
                  setState(() {});
                }),
                DateField(label: tr('payDate'), value: payDate, onChanged: (v) {
                  setState(() => payDate = v);
                  _m()['date'] = v;
                  app.changed();
                })),
            gap,
            row2(
                DropdownButtonFormField<String>(
                  value: mode,
                  decoration: InputDecoration(labelText: tr('mode')),
                  items: [DropdownMenuItem(value: 'online', child: Text(tr('online'))), DropdownMenuItem(value: 'cash', child: Text(tr('cash')))],
                  onChanged: (v) {
                    setState(() {
                      mode = v ?? 'online';
                      if (mode == 'cash') utr.clear();
                    });
                    final m = _m();
                    m['mode'] = mode;
                    if (mode == 'cash') m['utr'] = '';
                    app.changed();
                  },
                ),
                field(utr, tr('utr'), type: TextInputType.number, enabled: mode != 'cash', onChanged: (v) {
                  _m()['utr'] = v;
                  app.changed();
                })),
            gap,
            field(note, tr('note'), lines: 2, onChanged: (v) {
              _m()['note'] = v;
              app.changed();
            }),
          ])),
    ]);
  }

  Widget _dayCell(BuildContext context, int d, dynamic v, bool isToday) {
    final cs = Theme.of(context).colorScheme;
    final has = v != null;
    final zero = has && nd(v) == 0;
    final bg = !has ? cs.surfaceContainerHighest.withOpacity(.5) : zero ? Brand.miss.withOpacity(.15) : Brand.paid.withOpacity(.15);
    final sc = !has ? cs.onSurfaceVariant : zero ? Brand.miss : Brand.paid;
    final selected = sel.contains(d);
    return GestureDetector(
      onTap: () => setState(() => selected ? sel.remove(d) : sel.add(d)),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: selected ? cs.primary : (isToday ? Brand.gold : Colors.transparent), width: selected ? 2.5 : 1.5),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$d', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          Text(!has ? '·' : zero ? '0' : '${num2(nd(v))}L', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: sc)),
        ]),
      ),
    );
  }
}
