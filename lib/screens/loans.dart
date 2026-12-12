import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

Color instColor(String st) {
  switch (st) {
    case 'paid':
      return Brand.paid;
    case 'notyet':
    case 'lapsed':
      return Brand.miss;
    case 'forgot':
      return Brand.gold;
    case 'dueToday':
      return Brand.up;
    default:
      return Colors.grey;
  }
}

String instLabel(String st) {
  switch (st) {
    case 'paid':
      return tr('paid');
    case 'notyet':
      return tr('notYet');
    case 'lapsed':
      return tr('lapsed');
    case 'forgot':
      return tr('forgot');
    case 'dueToday':
      return tr('dueToday');
    default:
      return tr('upcoming');
  }
}

/// Bottom sheet where the user says what happened with one EMI.
Future<void> showEmiSheet(BuildContext context, Map<String, dynamic> l, int i) async {
  final date = emiDateOf(l, i);
  final isFuture = dleft(date) > 0;
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('payYourEmi'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        Text('${sv(l['name'])} · ${i + 1}/${loanTotal(l)} · ${dLabel(date)} · ${inr(nd(l['emi']))}', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(tr('pickStatus')),
        const SizedBox(height: 12),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.paid),
            onPressed: () {
              marksOf(l)['$i'] = 'paid';
              app.changed();
              Navigator.pop(ctx);
            },
            child: Text(tr('paid'))),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: isFuture
                ? null
                : () {
                    marksOf(l)['$i'] = 'notyet';
                    app.changed();
                    Navigator.pop(ctx);
                  },
            child: Text(tr('notYet'))),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: isFuture
                ? null
                : () {
                    marksOf(l)['$i'] = 'lapsed';
                    app.changed();
                    Navigator.pop(ctx);
                  },
            child: Text(tr('lapsed'))),
        if (marksOf(l)['$i'] != null)
          TextButton(
              onPressed: () {
                marksOf(l).remove('$i');
                app.changed();
                Navigator.pop(ctx);
              },
              child: Text(tr('clear'))),
      ]),
    ),
  );
}

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});
  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  final name = TextEditingController();
  final lender = TextEditingController();
  final amount = TextEditingController();
  final emi = TextEditingController();
  final tenure = TextEditingController();
  final done = TextEditingController(text: '0');
  bool years = false;
  String first = '';
  final open = <int>{};

  int get totalEmis => (int.tryParse(tenure.text) ?? 0) * (years ? 12 : 1);

  void _add() {
    final em = double.tryParse(emi.text) ?? 0, tot = totalEmis;
    if (name.text.trim().isEmpty || em <= 0 || tot <= 0 || first.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final id = ni(app.db['loanId']);
    app.db['loanId'] = id + 1;
    final already = (int.tryParse(done.text) ?? 0).clamp(0, tot);
    final marks = <String, dynamic>{for (var i = 0; i < already; i++) '$i': 'paid'};
    (app.db['loans'] as List).add({
      'id': id,
      'name': name.text.trim(),
      'app': lender.text.trim().isEmpty ? '-' : lender.text.trim(),
      'amount': double.tryParse(amount.text) ?? 0,
      'emi': em,
      'total': tot,
      'first': first,
      'marks': marks,
    });
    for (final c in [name, lender, amount, emi, tenure]) {
      c.clear();
    }
    done.text = '0';
    first = '';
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
      rem += (loanTotal(l) - loanPaid(l)) * nd(l['emi']);
    }
    final lastS = first.isEmpty || totalEmis <= 0 ? '' : fmtD(addMonthsClamped(parseD(first), totalEmis - 1));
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
            row2(field(amount, tr('loanAmt'), type: numType), field(emi, tr('emiAmt'), type: numType)),
            gap,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: field(tenure, tr('tenure'), type: TextInputType.number, onChanged: (_) => setState(() {}))),
              const SizedBox(width: 10),
              ChoiceChip(label: Text(tr('months')), selected: !years, onSelected: (_) => setState(() => years = false)),
              const SizedBox(width: 6),
              ChoiceChip(label: Text(tr('years')), selected: years, onSelected: (_) => setState(() => years = true)),
            ]),
            const SizedBox(height: 8),
            kvRow(context, tr('totalEmisAuto'), '$totalEmis'),
            gap,
            DateField(label: tr('firstDue'), value: first, onChanged: (v) => setState(() => first = v)),
            if (lastS.isNotEmpty) kvRow(context, tr('lastDue'), dLabel(lastS)),
            gap,
            field(done, tr('alreadyPaid'), type: TextInputType.number),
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
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Expanded(child: Text(sv(l['name']), style: const TextStyle(fontWeight: FontWeight.w700))), tagChip('${tr('paid')} · ${sv(l['when'])}', 'paid')]),
                            Text('${l['app']} · ${nd(l['amount']) > 0 ? '${inr(nd(l['amount']))} · ' : ''}${l['total']} × ${inr(nd(l['emi']))}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          ]),
                        ),
                        IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                          if (await confirmDelete(context)) {
                            (app.db['loanArch'] as List).removeWhere((x) => identical(x, l));
                            app.changed();
                            setState(() {});
                          }
                        }),
                      ]),
                    ),
                ])),
    ]);
  }

  Widget _loanCard(BuildContext context, Map<String, dynamic> l, ColorScheme cs) {
    final id = ni(l['id']);
    final total = loanTotal(l), paidN = loanPaid(l);
    final complete = loanComplete(l);
    final st = app.loanStatus(l);
    final isOpen = open.contains(id);
    final prompts = promptIdx(l);
    int? nextI;
    for (var i = 0; i < total; i++) {
      final s = marksOf(l)['$i'];
      if (s != 'paid' && s != 'lapsed') {
        nextI = i;
        break;
      }
    }
    var lapsedN = 0;
    marksOf(l).forEach((k, v) {
      if (v == 'lapsed') lapsedN++;
    });
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(sv(l['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
            tagChip(complete ? tr('fullyPaid') : tr(st), st),
            IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
              if (await confirmDelete(context)) {
                (app.db['loans'] as List).removeWhere((x) => identical(x, l));
                app.changed();
                setState(() {});
              }
            }),
          ]),
          progressBar(total == 0 ? 0 : paidN / total),
          kvRow(context, '$paidN/$total · ${total - paidN} ${tr('emiLeft')}', inr(nd(l['emi']))),
          if (nextI != null && !complete) kvRow(context, tr('nextDue'), dLabel(emiDateOf(l, nextI)), top: true),
          kvRow(context, tr('lastDue'), dLabel(lastEmiDate(l)), top: true),
          if (prompts.isNotEmpty && !complete) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: instColor(instStatus(l, prompts.first)).withOpacity(.14), borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('payYourEmi')} · ${dLabel(emiDateOf(l, prompts.first))}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${instLabel(instStatus(l, prompts.first))}${prompts.length > 1 ? ' · ${prompts.length} ${tr('emisPending')}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Brand.paid, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                      onPressed: () {
                        marksOf(l)['${prompts.first}'] = 'paid';
                        app.changed();
                        setState(() {});
                      },
                      child: Text(tr('paid'))),
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                      onPressed: () {
                        marksOf(l)['${prompts.first}'] = 'notyet';
                        app.changed();
                        setState(() {});
                      },
                      child: Text(tr('notYet'))),
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                      onPressed: () {
                        marksOf(l)['${prompts.first}'] = 'lapsed';
                        app.changed();
                        setState(() {});
                      },
                      child: Text(tr('lapsed'))),
                ]),
              ]),
            ),
          ],
          if (isOpen) ...[
            const SizedBox(height: 6),
            kvRow(context, tr('lender'), sv(l['app']), top: true),
            if (nd(l['amount']) > 0) kvRow(context, tr('loanAmt'), inr(nd(l['amount'])), top: true),
            kvRow(context, tr('leftAmt'), inr((total - paidN) * nd(l['emi'])), top: true),
            kvRow(context, tr('firstDue'), dLabel(sv(l['first'])), top: true),
            if (lapsedN > 0) kvRow(context, tr('lapsed'), '$lapsedN', vc: Brand.miss, top: true),
            const SizedBox(height: 8),
            Text(tr('schedule'), style: const TextStyle(fontWeight: FontWeight.w800)),
            for (var i = 0; i < total; i++)
              InkWell(
                onTap: () async {
                  await showEmiSheet(context, l, i);
                  if (mounted) setState(() {});
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    SizedBox(width: 30, child: Text('${i + 1}', style: TextStyle(color: cs.onSurfaceVariant))),
                    Expanded(child: Text(dLabel(emiDateOf(l, i)))),
                    tagChip(instLabel(instStatus(l, i)), instStatus(l, i) == 'paid' ? 'paid' : instStatus(l, i) == 'future' ? 'upcoming' : instStatus(l, i) == 'dueToday' ? 'upcoming' : instStatus(l, i) == 'forgot' ? 'gold' : 'missed'),
                  ]),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            if (complete)
              Expanded(
                child: FilledButton(
                    onPressed: () {
                      (app.db['loanArch'] as List).insert(0, {'name': l['name'], 'app': l['app'], 'amount': l['amount'], 'emi': l['emi'], 'total': l['total'], 'when': mLabel(curM())});
                      (app.db['loans'] as List).removeWhere((x) => identical(x, l));
                      app.changed();
                      setState(() {});
                    },
                    child: Text(tr('archive'))),
              ),
            if (complete) const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => setState(() => isOpen ? open.remove(id) : open.add(id)), child: Text(isOpen ? tr('hide') : tr('details')))),
          ]),
        ]));
  }
}
