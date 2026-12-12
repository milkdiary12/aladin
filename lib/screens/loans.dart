import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});
  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  final name = TextEditingController();
  final lender = TextEditingController();
  final no = TextEditingController();
  final emi = TextEditingController();
  final total = TextEditingController();
  final done = TextEditingController(text: '0');
  final due = TextEditingController();
  final open = <int>{};

  void _add() {
    final em = double.tryParse(emi.text) ?? 0, tot = int.tryParse(total.text) ?? 0;
    if (name.text.trim().isEmpty || em <= 0 || tot <= 0) {
      toast(context, tr('fillAll'));
      return;
    }
    final id = ni(app.db['loanId']);
    app.db['loanId'] = id + 1;
    (app.db['loans'] as List).add({
      'id': id,
      'name': name.text.trim(),
      'app': lender.text.trim().isEmpty ? '-' : lender.text.trim(),
      'no': no.text.trim().isEmpty ? '-' : no.text.trim(),
      'emi': em,
      'total': tot,
      'paidN': (int.tryParse(done.text) ?? 0).clamp(0, tot),
      'due': (int.tryParse(due.text) ?? 1).clamp(1, 31),
      'paidMonth': '',
    });
    for (final c in [name, lender, no, emi, total, due]) {
      c.clear();
    }
    done.text = '0';
    app.changed();
    toast(context, tr('added'));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final loans = app.L('loans');
    final act = app.activeLoans;
    double mEmi = 0, rem = 0;
    for (final l in act) {
      mEmi += nd(l['emi']);
      rem += (ni(l['total']) - ni(l['paidN'])) * nd(l['emi']);
    }
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('loans'), sub: tr('loanSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'loan'), child: Text(tr('export')))),
      Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: Brand.heroGradient, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('monthEmi'), style: const TextStyle(color: Colors.white70, fontSize: 12)),
          Text(inr(mEmi), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
          Text('${tr('remaining')} ${inr(rem)} · ${act.length} ${tr('active')}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      for (final l in loans) _loanCard(context, l, cs),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addLoan')),
            row2(field(name, tr('loanName')), field(lender, tr('lender'))),
            gap,
            row2(field(no, tr('loanNo')), field(emi, tr('emiAmt'), type: numType)),
            gap,
            row2(field(total, tr('totalEmis'), type: TextInputType.number), field(done, tr('alreadyPaid'), type: TextInputType.number)),
            gap,
            field(due, tr('dueDay'), type: TextInputType.number),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _add, child: Text(tr('add')))),
          ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Row(children: [Expanded(child: Text(tr('archived'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))), Text(tr('kept'), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))]),
      ),
      card(context,
          child: app.L('loanArch').isEmpty
              ? Text(tr('nothing'))
              : Column(children: [
                  for (final l in app.L('loanArch'))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Expanded(child: Text(sv(l['name']), style: const TextStyle(fontWeight: FontWeight.w700))), tagChip('${tr('paid')} · ${sv(l['when'])}', 'paid')]),
                        Text('${l['app']} · ${l['no']} · ${l['total']} × ${inr(nd(l['emi']))}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                      ]),
                    ),
                ])),
    ]);
  }

  Widget _loanCard(BuildContext context, Map<String, dynamic> l, ColorScheme cs) {
    final id = ni(l['id']);
    final total = ni(l['total']), paidN = ni(l['paidN']);
    final complete = paidN >= total;
    final st = app.loanStatus(l);
    final isOpen = open.contains(id);
    final paidThis = l['paidMonth'] == curM();
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(sv(l['name']), style: const TextStyle(fontWeight: FontWeight.w800))), tagChip(complete ? tr('fullyPaid') : tr(st), st)]),
          const SizedBox(height: 8),
          progressBar(total == 0 ? 0 : paidN / total),
          kvRow(context, '$paidN/$total · ${total - paidN} ${tr('emiLeft')}', inr(nd(l['emi']))),
          if (isOpen) ...[
            kvRow(context, tr('lender'), sv(l['app']), top: true),
            kvRow(context, tr('loanNo'), sv(l['no']), top: true),
            kvRow(context, tr('leftAmt'), inr((total - paidN) * nd(l['emi'])), top: true),
            kvRow(context, tr('dueDay'), '${l['due']}', top: true),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: complete
                  ? FilledButton(
                      onPressed: () {
                        (app.db['loanArch'] as List).insert(0, {'name': l['name'], 'app': l['app'], 'no': l['no'], 'emi': l['emi'], 'total': l['total'], 'when': mLabel(curM())});
                        (app.db['loans'] as List).removeWhere((x) => identical(x, l));
                        app.changed();
                        setState(() {});
                      },
                      child: Text(tr('archive')))
                  : FilledButton(
                      onPressed: paidThis
                          ? null
                          : () {
                              l['paidN'] = paidN + 1;
                              l['paidMonth'] = curM();
                              app.changed();
                              toast(context, paidN + 1 >= total ? tr('fullyPaid') : tr('emiDone'));
                              setState(() {});
                            },
                      child: Text(paidThis ? tr('emiDone') : tr('markEmi'))),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => setState(() => isOpen ? open.remove(id) : open.add(id)), child: Text(isOpen ? tr('hide') : tr('details'))),
          ]),
        ]));
  }
}
