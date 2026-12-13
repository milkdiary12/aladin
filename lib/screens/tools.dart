import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data.dart';
import '../i18n.dart';
import '../insights.dart';
import '../ui.dart';
import 'study_track.dart';

const _icons = {
  'bill': Icons.receipt_long_outlined,
  'emi': Icons.account_balance_wallet_outlined,
  'emiSoon': Icons.account_balance_wallet_outlined,
  'task': Icons.check_circle_outline,
  'study': Icons.school_outlined,
  'exam': Icons.event_note_outlined,
  'vac': Icons.work_outline,
  'hhitem': Icons.shopping_basket_outlined,
  'cyl': Icons.local_fire_department_outlined,
  'stock': Icons.inventory_2_outlined,
};

// ------------------------------------------------------------------ reminders
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = buildReminders();
    final today = todayS();
    final lateL = list.where((r) => r.date.compareTo(today) < 0).toList();
    final now = list.where((r) => r.date == today).toList();
    final soon = list.where((r) => r.date.compareTo(today) > 0).toList();
    Widget tile(Rem r) => card(context,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        onTap: () => nav.value = r.nav,
        child: Row(children: [
          Icon(_icons[r.kind] ?? Icons.notifications_none, color: r.isLate ? Brand.miss : cs.primary),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)), Text(r.sub, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
          Text(dLabel(r.date), style: TextStyle(fontSize: 12, color: r.isLate ? Brand.miss : cs.onSurfaceVariant)),
        ]));
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('remindersT'), sub: '${list.length}'),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('allClear')))),
      if (lateL.isNotEmpty) sectionRow(context, tr('overdue')),
      for (final r in lateL) tile(r),
      if (now.isNotEmpty) sectionRow(context, tr('hToday')),
      for (final r in now) tile(r),
      if (soon.isNotEmpty) sectionRow(context, tr('hUpcoming')),
      for (final r in soon) tile(r),
    ]);
  }
}

// ------------------------------------------------------------------ search
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final q = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hits = searchAll(q.text);
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('search')),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: field(q, tr('searchHint'), onChanged: (_) => setState(() {}))),
      if (q.text.trim().length >= 2 && hits.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('nothing')))),
      for (final h in hits)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            onTap: () => nav.value = h.nav,
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(h.title, style: const TextStyle(fontWeight: FontWeight.w600)), if (h.sub.isNotEmpty) Text(h.sub, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))])),
              tagChip(h.module, 'upcoming'),
            ])),
    ]);
  }
}

// ------------------------------------------------------------------ reports
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool yearly = false;
  int offset = 0;

  List<String> _months() {
    if (!yearly) return [addM(curM(), offset)];
    final y = DateTime.now().year + offset;
    return [for (var i = 1; i <= 12; i++) '$y-${i.toString().padLeft(2, '0')}'];
  }

  Future<void> _csv(List<String> months) async {
    final b = StringBuffer('Month,Milk,Rent,Electricity,Household,Gas,Total\n');
    for (final m in months) {
      final s = app.monthSpend(m);
      final t = s.values.fold<double>(0, (a, c) => a + c);
      b.writeln('$m,${s['milk']},${s['rent']},${s['bijli']},${s['ghar']},${s['gas']},$t');
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ALADIN_report_${months.first}${yearly ? '' : ''}.csv');
    await f.writeAsString(b.toString());
    await Share.shareXFiles([XFile(f.path)], text: 'ALADIN+');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final months = _months();
    final spends = [for (final m in months) app.monthSpend(m)];
    final cats = {'milk': tr('milk'), 'rent': tr('rent'), 'bijli': tr('bijli'), 'ghar': tr('hRecords'), 'gas': tr('hGas')};
    final byCat = {for (final k in cats.keys) k: spends.fold<double>(0, (a, s) => a + s[k]!)};
    final totals = [for (final s in spends) s.values.fold<double>(0, (a, b) => a + b)];
    final total = totals.fold<double>(0, (a, b) => a + b);
    final maxT = totals.fold<double>(1, (a, b) => b > a ? b : a);
    var paid = 0.0;
    for (final m in months) {
      for (final p in app.paymentsOf(m)) {
        paid += nd(p['amt']);
      }
    }
    final from = '${months.first}-01', to = '${months.last}-31';
    final hrs = hoursBetween(from, to);
    final mocks = app.SL('mocks').where((m) => sv(m['d']).compareTo(from) >= 0 && sv(m['d']).compareTo(to) <= 0).toList();
    var emiN = 0;
    double emiAmt = 0;
    for (final l in app.L('loans')) {
      ((l['pd'] as Map?) ?? {}).forEach((i, d) {
        if ('$d'.compareTo(from) >= 0 && '$d'.compareTo(to) <= 0) {
          emiN++;
          emiAmt += instAmt(l, int.parse('$i'));
        }
      });
    }
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('reportsT'), trailing: OutlinedButton.icon(onPressed: () => _csv(months), icon: const Icon(Icons.table_chart_outlined, size: 18), label: const Text('CSV'))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          ChoiceChip(label: Text(tr('monthly')), selected: !yearly, onSelected: (_) => setState(() {
                yearly = false;
                offset = 0;
              })),
          const SizedBox(width: 8),
          ChoiceChip(label: Text(tr('yearly')), selected: yearly, onSelected: (_) => setState(() {
                yearly = true;
                offset = 0;
              })),
          const Spacer(),
          IconButton(onPressed: () => setState(() => offset--), icon: const Icon(Icons.chevron_left)),
          Text(yearly ? '${DateTime.now().year + offset}' : mLabel(months.first), style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(onPressed: offset == 0 ? null : () => setState(() => offset++), icon: const Icon(Icons.chevron_right)),
        ]),
      ),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('hSpent'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            Text(inr(total), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: cs.primary)),
            kvRow(context, tr('billsPaid'), inr(paid), top: true),
          ])),
      if (yearly)
        card(context,
            child: SizedBox(
              height: 110,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < months.length; i++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(height: 80 * totals[i] / maxT + 1.5, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: totals[i] > 0 ? cs.primary : cs.outlineVariant, borderRadius: BorderRadius.circular(3))),
                      const SizedBox(height: 4),
                      Text(mLabel(months[i]).split(' ').first.substring(0, 1), style: const TextStyle(fontSize: 10)),
                    ]),
                  ),
              ]),
            )),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('hCatSpend')),
            for (final e in byCat.entries.where((e) => e.value > 0))
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [Row(children: [Expanded(child: Text(cats[e.key]!)), Text(inr(e.value), style: const TextStyle(fontWeight: FontWeight.w700))]), const SizedBox(height: 3), progressBar(total == 0 ? 0 : e.value / total)])),
            if (total == 0) Text(tr('nothing')),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('personalSummary')),
            kvRow(context, tr('totalHours'), fmtH(hrs)),
            kvRow(context, tr('tabMock'), mocks.isEmpty ? '0' : '${mocks.length} · ${(mocks.fold<double>(0, (a, m) => a + mockStats(m)['pct']!) / mocks.length).toStringAsFixed(1)}%', top: true),
            kvRow(context, tr('emiPaidN'), '$emiN · ${inr(emiAmt)}', top: true),
          ])),
    ]);
  }
}
