import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';
import 'household.dart';
import 'ledgers.dart';
import 'milk.dart';
import 'inventory.dart';
import 'notes.dart';

/// Household workspace: one tab bar over Overview, Milk, Rent, Electricity and Grocery & records.
class HouseholdHub extends StatelessWidget {
  final int section; // 10 overview, 1 milk, 2 rent, 3 bijli, 4 records
  const HouseholdHub({super.key, required this.section});

  static const _tabs = [
    [10, 'hOverview', Icons.dashboard_outlined],
    [1, 'milk', Icons.local_drink_outlined],
    [2, 'rent', Icons.house_outlined],
    [3, 'bijli', Icons.bolt_outlined],
    [4, 'hRecords', Icons.receipt_long_outlined],
    [12, 'invShop', Icons.inventory_2_outlined],
    [13, 'notesRec', Icons.sticky_note_2_outlined],
  ];

  Widget _body() {
    switch (section) {
      case 1:
        return const MilkScreen();
      case 2:
        return const RentScreen();
      case 3:
        return const BijliScreen();
      case 4:
        return const HouseholdScreen();
      case 12:
        return const InventoryScreen();
      case 13:
        return const NotesScreen();
      default:
        return const HouseholdOverview();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        color: cs.surface,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final t in _tabs)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(t[2] as IconData, size: 18, color: section == t[0] ? cs.primary : cs.onSurfaceVariant),
                  label: Text(tr(t[1] as String)),
                  selected: section == t[0],
                  showCheckmark: false,
                  onSelected: (_) => nav.value = t[0] as int,
                ),
              ),
          ]),
        ),
      ),
      const Divider(height: 1),
      Expanded(child: KeyedSubtree(key: ValueKey('hub$section'), child: _body())),
    ]);
  }
}

class HouseholdOverview extends StatefulWidget {
  const HouseholdOverview({super.key});
  @override
  State<HouseholdOverview> createState() => _HouseholdOverviewState();
}

class _HouseholdOverviewState extends State<HouseholdOverview> {
  String m = curM();

  double _sum(Map<String, double> x) => x.values.fold<double>(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final spend = app.monthSpend(m);
    final prev = app.monthSpend(addM(m, -1));
    final total = _sum(spend);
    final prevTotal = _sum(prev);
    final pays = app.paymentsOf(m);
    double paidBills = 0;
    for (final p in pays) {
      paidBills += nd(p['amt']);
    }
    final billTotal = spend['milk']! + spend['rent']! + spend['bijli']!;
    final pendBills = billTotal - paidBills;
    final pending = app.homeBills().where((b) => b.nav >= 1 && b.nav <= 4 && b.status != 'paid').toList();
    final names = {'milk': tr('milk'), 'rent': tr('rent'), 'bijli': tr('bijli'), 'ghar': tr('hRecords'), 'gas': tr('hGas')};
    final upcoming = app.L('groc').where((g) => sv(g['rem']).isNotEmpty && g['remDone'] != true).toList()..sort((a, b) => sv(a['rem']).compareTo(sv(b['rem'])));
    final months = [for (var k = 5; k >= 0; k--) addM(m, -k)];
    final totals = [for (final x in months) _sum(app.monthSpend(x))];
    final maxV = totals.fold<double>(1, (a, b) => b > a ? b : a);
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('hHousehold'), sub: mLabel(m), trailing: OutlinedButton(onPressed: () => showExport(context, 'all'), child: Text(tr('export')))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          IconButton(onPressed: () => setState(() => m = addM(m, -1)), icon: const Icon(Icons.chevron_left)),
          Expanded(child: Center(child: Text(mLabel(m), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)))),
          IconButton(onPressed: m == curM() ? null : () => setState(() => m = addM(m, 1)), icon: const Icon(Icons.chevron_right)),
        ]),
      ),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('hSpent'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            Text(inr(total), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: cs.primary)),
            if (prevTotal > 0) Text('${mLabel(addM(m, -1))}: ${inr(prevTotal)} (${total >= prevTotal ? '+' : '-'}${inr((total - prevTotal).abs())})', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            if (billTotal > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Text('${tr('paidPending')}: ${inr(paidBills)} / ${inr(pendBills > 0 ? pendBills : 0)}', style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ],
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('trend6')),
            SizedBox(
              height: 110,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var k = 0; k < months.length; k++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(totals[k] == 0 ? '' : inr(totals[k]).replaceAll('₹', ''), style: const TextStyle(fontSize: 9)),
                      const SizedBox(height: 2),
                      Container(height: 70 * totals[k] / maxV + 2, margin: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: months[k] == m ? cs.primary : cs.primary.withOpacity(.3), borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 4),
                      Text(mLabel(months[k]).split(' ').first, style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
              ]),
            ),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('hCatSpend')),
            for (final e in spend.entries.where((e) => e.value > 0))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text(names[e.key] ?? e.key)), Text(inr(e.value), style: const TextStyle(fontWeight: FontWeight.w700))]),
                  const SizedBox(height: 4),
                  progressBar(total == 0 ? 0 : e.value / total),
                ]),
              ),
            if (total == 0) Text(tr('nothing')),
          ])),
      if (pays.isNotEmpty)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              stitle(tr('payHistory')),
              for (final p in pays)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Text('${names[p['src']] ?? p['src']}${sv(p['date']).isEmpty ? '' : ' · ${dLabel(sv(p['date']))}'} · ${p['mode'] == 'cash' ? tr('cash') : tr('online')}')),
                    Text(inr(nd(p['amt'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
            ])),
      if (m == curM()) ...[
        sectionRow(context, tr('hPendList')),
        if (pending.isEmpty) card(context, child: Text(tr('hAllPaid'))),
        for (final b in pending)
          card(context,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              onTap: () => nav.value = b.nav,
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(b.title, style: const TextStyle(fontWeight: FontWeight.w600)), Text(b.sub, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(inr(b.amt), style: const TextStyle(fontWeight: FontWeight.w800)), tagChip(tr(b.status), b.status)]),
              ])),
      ],
      if (upcoming.isNotEmpty) ...[
        sectionRow(context, tr('hUpcoming')),
        card(context,
            child: Column(children: [
              for (final g in upcoming.take(5))
                Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [Expanded(child: Text(sv(g['i']))), Text(dLabel(sv(g['rem'])), style: TextStyle(color: dleft(sv(g['rem'])) < 0 ? Brand.miss : cs.onSurfaceVariant, fontSize: 12))])),
            ])),
      ],
    ]);
  }
}

/// Secondary destinations: Loans, other expenses, settings.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final items = [
      [14, 'remindersT', Icons.notifications_none],
      [15, 'search', Icons.search],
      [16, 'reportsT', Icons.bar_chart_outlined],
      [5, 'hLoans', Icons.account_balance_wallet_outlined],
      [8, 'hOtherExp', Icons.add_circle_outline],
      [9, 'hSettings', Icons.settings_outlined],
    ];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('hMore')),
      for (final it in items)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            onTap: () => nav.value = it[0] as int,
            child: Row(children: [
              Icon(it[2] as IconData, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(child: Text(tr(it[1] as String), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              const Icon(Icons.chevron_right),
            ])),
    ]);
  }
}
