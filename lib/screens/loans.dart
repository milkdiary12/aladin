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

/// Asks for the bill amount of one credit-line cycle.
Future<void> editCycleAmount(BuildContext context, Map<String, dynamic> l, int i) async {
  final c = TextEditingController(text: nd(instAmt(l, i)) > 0 ? num2(instAmt(l, i)) : '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('cycleBill')),
      content: field(c, tr('cycleBill'), type: numType),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('save'))),
      ],
    ),
  );
  if (ok == true) {
    (cyclesOf(l)[i] as Map)['amt'] = double.tryParse(c.text) ?? 0;
    app.changed();
  }
}

/// Bottom sheet where the user says what happened with one EMI (or one credit-line cycle).
Future<void> showEmiSheet(BuildContext context, Map<String, dynamic> l, int i) async {
  final date = instDate(l, i);
  final isFuture = dleft(date) > 0;
  void set(BuildContext ctx, String? st) {
    markInst(l, i, st);
    app.changed();
    Navigator.pop(ctx);
  }

  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('payYourEmi'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        Text('${sv(l['name'])} · ${i + 1}/${isCredit(l) ? '∞' : '${loanTotal(l)}'} · ${dLabel(date)} · ${inr(instAmt(l, i))}', style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(tr('pickStatus')),
        const SizedBox(height: 12),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Brand.paid), onPressed: () => set(ctx, 'paid'), child: Text(tr('paid'))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: isFuture ? null : () => set(ctx, 'notyet'), child: Text(tr('notYet'))),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: isFuture ? null : () => set(ctx, 'lapsed'), child: Text(tr('lapsed'))),
        if (marksOf(l)['$i'] != null) TextButton(onPressed: () => set(ctx, null), child: Text(tr('clear'))),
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
  final extra = TextEditingController();
  final tenure = TextEditingController();
  final done = TextEditingController();
  bool years = false;
  String type = 'emi';
  String first = '';
  final open = <int>{};

  bool get credit => type == 'credit';
  int get totalEmis => (int.tryParse(tenure.text) ?? 0) * (years ? 12 : 1);

  void _add() {
    final em = double.tryParse(emi.text) ?? 0, tot = totalEmis;
    if (name.text.trim().isEmpty || first.isEmpty || (credit ? false : (em <= 0 || tot <= 0))) {
      toast(context, tr('fillAll'));
      return;
    }
    final id = ni(app.db['loanId']);
    app.db['loanId'] = id + 1;
    final base = <String, dynamic>{
      'id': id,
      'type': type,
      'name': name.text.trim(),
      'app': lender.text.trim().isEmpty ? '-' : lender.text.trim(),
      'amount': double.tryParse(amount.text) ?? 0,
      'first': first,
      'marks': <String, dynamic>{},
    };
    if (credit) {
      base['cycle'] = 15;
      base['emi'] = 0.0;
      base['total'] = 0;
      base['cycles'] = [
        {'due': first, 'amt': em}
      ];
    } else {
      final already = (int.tryParse(done.text) ?? 0).clamp(0, tot);
      base['emi'] = em;
      base['extra'] = double.tryParse(extra.text) ?? 0;
      base['total'] = tot;
      base['marks'] = <String, dynamic>{for (var i = 0; i < already; i++) '$i': 'paid'};
    }
    (app.db['loans'] as List).add(base);
    for (final c in [name, lender, amount, emi, extra, tenure, done]) {
      c.clear();
    }
    first = '';
    type = 'emi';
    years = false;
    app.changed();
    toast(context, tr('added'));
    setState(() {});
  }

  /// Amount still to be paid on an EMI loan, including the extra charges on the first EMI.
  double _remaining(Map<String, dynamic> l) {
    double r = 0;
    if (isCredit(l)) {
      for (var i = 0; i < instCount(l); i++) {
        final s = marksOf(l)['$i'];
        if (s != 'paid' && s != 'lapsed') r += instAmt(l, i);
      }
      return r;
    }
    for (var i = 0; i < instCount(l); i++) {
      final s = marksOf(l)['$i'];
      if (s != 'paid' && s != 'lapsed') r += instAmt(l, i);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final loans = [...app.L('loans')]..sort((a, b) => nextDueDate(a).compareTo(nextDueDate(b)));
    final act = app.activeLoans;
    double mEmi = 0, rem = 0;
    final cm = curM();
    for (final l in act) {
      for (var i = 0; i < instCount(l); i++) {
        if (instDate(l, i).startsWith(cm)) mEmi += instAmt(l, i);
      }
      rem += _remaining(l);
    }
    final lastS = first.isEmpty || totalEmis <= 0 ? '' : fmtD(addMonthsClamped(parseD(first), totalEmis - 1));
    final firstTotal = (double.tryParse(emi.text) ?? 0) + (double.tryParse(extra.text) ?? 0);
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('loans'), sub: tr('loanSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'loan'), child: Text(tr('export')))),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('addLoan')),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: type,
              decoration: InputDecoration(labelText: tr('loanType')),
              items: [DropdownMenuItem(value: 'emi', child: Text(tr('typeLoan'))), DropdownMenuItem(value: 'credit', child: Text(tr('typeCredit')))],
              onChanged: (v) => setState(() => type = v ?? 'emi'),
            ),
            gap,
            row2(field(name, tr('loanName')), field(lender, tr('lender'))),
            gap,
            if (credit) ...[
              row2(field(amount, tr('creditLimit'), type: numType), field(emi, tr('cycleBill'), type: numType)),
              gap,
              DateField(label: tr('cycleDue'), value: first, onChanged: (v) => setState(() => first = v)),
              const SizedBox(height: 6),
              Text(tr('creditHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ] else ...[
              row2(field(amount, tr('loanAmt'), type: numType), field(emi, tr('emiAmt'), type: numType, onChanged: (_) => setState(() {}))),
              gap,
              field(extra, tr('extraCharges'), type: numType, onChanged: (_) => setState(() {})),
              const SizedBox(height: 4),
              Text(tr('extraHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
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
              if ((double.tryParse(extra.text) ?? 0) > 0) kvRow(context, tr('firstWith'), inr(firstTotal), top: true),
              gap,
              field(done, tr('alreadyPaid'), type: TextInputType.number),
            ],
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _add, child: Text(tr('add')))),
          ])),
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
      sectionRow(context, tr('yourLoans')),
      if (loans.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final l in loans) _loanCard(context, l, cs),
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
                            Text(l['type'] == 'credit' ? '${l['app']} · ${tr('typeCredit')}' : '${l['app']} · ${nd(l['amount']) > 0 ? '${inr(nd(l['amount']))} · ' : ''}${l['total']} × ${inr(nd(l['emi']))}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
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
    final cr = isCredit(l);
    final total = instCount(l), paidN = loanPaid(l);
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
    void mark(int i, String status) {
      markInst(l, i, status);
      app.changed();
      setState(() {});
    }

    final p0 = prompts.isEmpty ? null : prompts.first;
    return card(context,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(sv(l['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
            if (cr) Padding(padding: const EdgeInsets.only(right: 6), child: tagChip(tr('typeCredit'), 'gold')),
            tagChip(complete ? tr('fullyPaid') : tr(st), st),
            IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
              if (await confirmDelete(context)) {
                (app.db['loans'] as List).removeWhere((x) => identical(x, l));
                app.changed();
                setState(() {});
              }
            }),
          ]),
          if (!cr) progressBar(total == 0 ? 0 : paidN / total),
          if (cr)
            kvRow(context, '${sv(l['app'])} · ${tr('cycleDays')} ${ni(l['cycle']) <= 0 ? 15 : ni(l['cycle'])}', nd(l['amount']) > 0 ? inr(nd(l['amount'])) : '')
          else
            kvRow(context, '$paidN/$total · ${total - paidN} ${tr('emiLeft')}', inr(nd(l['emi']))),
          if (nextI != null && !complete) kvRow(context, tr('nextDue'), '${dLabel(instDate(l, nextI))} · ${instAmt(l, nextI) > 0 ? inr(instAmt(l, nextI)) : '-'}', top: true),
          if (!cr) kvRow(context, tr('lastDue'), dLabel(lastEmiDate(l)), top: true),
          if (p0 != null && !complete) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: instColor(instStatus(l, p0)).withOpacity(.14), borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('payYourEmi')} · ${dLabel(instDate(l, p0))} · ${inr(instAmt(l, p0))}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${instLabel(instStatus(l, p0))}${prompts.length > 1 ? ' · ${prompts.length} ${tr('emisPending')}' : ''}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: Brand.paid, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)), onPressed: () => mark(p0, 'paid'), child: Text(tr('paid'))),
                  OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)), onPressed: () => mark(p0, 'notyet'), child: Text(tr('notYet'))),
                  OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)), onPressed: () => mark(p0, 'lapsed'), child: Text(tr('lapsed'))),
                ]),
              ]),
            ),
          ],
          if (isOpen) ...[
            const SizedBox(height: 6),
            kvRow(context, tr('lender'), sv(l['app']), top: true),
            if (nd(l['amount']) > 0) kvRow(context, cr ? tr('creditLimit') : tr('loanAmt'), inr(nd(l['amount'])), top: true),
            if (!cr) kvRow(context, tr('leftAmt'), inr(_remaining(l)), top: true),
            if (!cr && nd(l['extra']) > 0) kvRow(context, tr('extraCharges').replaceAll(RegExp(r' \(.*\)'), ''), inr(nd(l['extra'])), top: true),
            kvRow(context, cr ? tr('cycleDue') : tr('firstDue'), dLabel(sv(l['first'])), top: true),
            if (lapsedN > 0) kvRow(context, tr('lapsed'), '$lapsedN', vc: Brand.miss, top: true),
            const SizedBox(height: 8),
            Text(cr ? tr('typeCredit') : tr('schedule'), style: const TextStyle(fontWeight: FontWeight.w800)),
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
                    Expanded(child: Text('${dLabel(instDate(l, i))} · ${instAmt(l, i) > 0 ? inr(instAmt(l, i)) : '-'}${((l['pd'] as Map?)?['$i']) != null ? ' · ${tr('paidOn')} ${dLabel(sv((l['pd'] as Map)['$i']))}' : ''}')),
                    if (cr && marksOf(l)['$i'] != 'paid') IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () async {
                      await editCycleAmount(context, l, i);
                      if (mounted) setState(() {});
                    }),
                    tagChip(instLabel(instStatus(l, i)), instStatus(l, i) == 'paid' ? 'paid' : instStatus(l, i) == 'future' ? 'upcoming' : instStatus(l, i) == 'dueToday' ? 'upcoming' : instStatus(l, i) == 'forgot' ? 'gold' : 'missed'),
                  ]),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Row(children: [
            if (complete || cr)
              Expanded(
                child: FilledButton(
                    onPressed: () {
                      (app.db['loanArch'] as List).insert(0, {'type': l['type'], 'name': l['name'], 'app': l['app'], 'amount': l['amount'], 'emi': l['emi'], 'total': l['total'], 'when': mLabel(curM())});
                      (app.db['loans'] as List).removeWhere((x) => identical(x, l));
                      app.changed();
                      setState(() {});
                    },
                    child: Text(cr ? tr('closeCredit') : tr('archive'))),
              ),
            if (complete || cr) const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => setState(() => isOpen ? open.remove(id) : open.add(id)), child: Text(isOpen ? tr('hide') : tr('details')))),
          ]),
        ]));
  }
}
