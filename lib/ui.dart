import 'package:flutter/material.dart';
import 'data.dart';
import 'i18n.dart';

/// Which screen is showing. 0 home, 1 milk, 2 rent, 3 bijli, 4 household records, 5 loans, 6 todo, 7 study, 8 other, 9 settings,
/// 10 household overview, 11 more, 12 inventory and shopping, 13 notes, 14 reminders, 15 search, 16 reports. 1-4 and 10 all live inside the Household tab.
final ValueNotifier<int> nav = ValueNotifier<int>(0);

/// Study tab to open when jumping in from Home ('log','subj','mock','rep','vac','exams').
final ValueNotifier<String> studyTab = ValueNotifier<String>('log');

class Brand {
  // Deep purple primary, lavender secondary, soft lavender-white background.
  static const indigo = Color(0xFF4A2C8F);
  static const indigo2 = Color(0xFF6A4BC4);
  static const lavender = Color(0xFFE9E1F7);
  static const bg = Color(0xFFF8F6FC);
  static const gold = Color(0xFFD98A00);
  static const goldSoft = Color(0xFFFFF2D3);
  static const up = Color(0xFF3A63C8);
  static const miss = Color(0xFFD6312F);
  static const paid = Color(0xFF1B8A52);
  static const heroGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3F2480), Color(0xFF5A38A8)]);
}

Color statusColor(String s) => s == 'upcoming' ? Brand.up : s == 'missed' ? Brand.miss : s == 'paid' ? Brand.paid : Brand.gold;

ThemeData buildTheme(Brightness b) {
  final cs = ColorScheme.fromSeed(seedColor: Brand.indigo, brightness: b, secondary: Brand.lavender, primary: b == Brightness.light ? Brand.indigo : null);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF121018) : Brand.bg,
    appBarTheme: const AppBarTheme(centerTitle: false),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: cs.surfaceContainerHighest.withOpacity(.5),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cs.outlineVariant)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: cs.outlineVariant)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16))),
  );
}

Widget card(BuildContext c, {required Widget child, EdgeInsets? margin, Color? color, bool dashed = false, VoidCallback? onTap}) {
  final cs = Theme.of(c).colorScheme;
  final box = Container(
    margin: margin ?? const EdgeInsets.fromLTRB(16, 0, 16, 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color ?? cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant), boxShadow: const [BoxShadow(color: Color(0x0F2A1458), blurRadius: 10, offset: Offset(0, 3))]),
    child: child,
  );
  if (onTap == null) return box;
  return GestureDetector(onTap: onTap, child: box);
}

Widget kvRow(BuildContext c, String l, String v, {Color? vc, bool big = false, bool top = false}) {
  final st = TextStyle(fontWeight: big ? FontWeight.w800 : FontWeight.w600, fontSize: big ? 16 : 14, color: vc);
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: top ? BoxDecoration(border: Border(top: BorderSide(color: Theme.of(c).colorScheme.outlineVariant))) : null,
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(l, style: TextStyle(fontSize: big ? 15 : 14, fontWeight: big ? FontWeight.w800 : FontWeight.w400))),
      const SizedBox(width: 10),
      Flexible(child: Text(v, textAlign: TextAlign.right, style: st)),
    ]),
  );
}

/// A column of key/value rows with separators.
Widget kvList(BuildContext c, List<List<dynamic>> rows) {
  return Column(children: [
    for (var i = 0; i < rows.length; i++)
      kvRow(c, rows[i][0] as String, rows[i][1] as String, vc: rows[i].length > 2 ? rows[i][2] as Color? : null, big: rows[i].length > 3 && rows[i][3] == true, top: i > 0),
  ]);
}

Widget stitle(String s) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)));

Widget tagChip(String text, String kind) {
  final c = statusColor(kind);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: c.withOpacity(.15), borderRadius: BorderRadius.circular(99)),
    child: Text(text.toUpperCase(), style: TextStyle(color: c, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: .5)),
  );
}

Widget sectionRow(BuildContext c, String title, {String? action, VoidCallback? onAction}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
      if (action != null) TextButton(onPressed: onAction, child: Text(action)),
    ]),
  );
}

Widget pageTop(BuildContext c, String title, {String? sub, Widget? trailing}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    child: Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
          if (sub != null) Text(sub, style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.onSurfaceVariant)),
        ]),
      ),
      if (trailing != null) trailing,
    ]),
  );
}

Widget field(TextEditingController ctl, String label, {TextInputType? type, bool enabled = true, int lines = 1, bool obscure = false, ValueChanged<String>? onChanged, String? hint}) {
  return TextField(
    controller: ctl,
    keyboardType: type,
    enabled: enabled,
    minLines: lines,
    maxLines: obscure ? 1 : (lines == 1 ? 1 : lines + 3),
    obscureText: obscure,
    onChanged: onChanged,
    decoration: InputDecoration(labelText: label, hintText: hint),
  );
}

const numType = TextInputType.numberWithOptions(decimal: true, signed: true);

Widget row2(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);
const gap = SizedBox(height: 10);

/// Tap-to-pick date field. Value is 'yyyy-MM-dd' or ''.
class DateField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  const DateField({super.key, required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final init = value.isEmpty ? DateTime.now() : parseD(value);
        final d = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2100));
        if (d != null) onChanged(fmtD(d));
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today, size: 18)),
        child: Text(value.isEmpty ? '-' : dLabel(value)),
      ),
    );
  }
}

class MonthDropdown extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  const MonthDropdown({super.key, required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final cur = curM();
    final items = monthsBetween(addM(cur, -36), addM(cur, 6));
    if (!items.contains(value)) items.add(value);
    items.sort();
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [for (final m in items.reversed) DropdownMenuItem(value: m, child: Text(mLabel(m)))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

Widget choiceChips<T>(List<T> values, T selected, String Function(T) label, ValueChanged<T> onTap) {
  return Wrap(spacing: 6, runSpacing: 6, children: [
    for (final v in values) ChoiceChip(label: Text(label(v)), selected: v == selected, onSelected: (_) => onTap(v)),
  ]);
}

void toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
}

Widget progressBar(double v) => ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: v.clamp(0, 1).toDouble(), minHeight: 8));

/// Balance block shared by milk, rent and electricity.
Widget balanceRows(BuildContext c, double open, double paid, double close, {String paidDate = ''}) {
  return Column(children: [
    if (open > 0) kvRow(c, tr('prevDue'), inr(open), vc: Brand.miss),
    if (open < 0) kvRow(c, tr('advAdj'), '-${inr(-open)}', vc: Brand.paid),
    kvRow(c, tr('paidL') + (paidDate.isEmpty ? '' : ' · ${dLabel(paidDate)}'), '-${inr(paid)}', vc: Brand.paid, top: true),
    kvRow(c, close > 0 ? tr('dueNext') : close < 0 ? tr('advNext') : tr('settled'), inr(close.abs()), vc: close > 0 ? Brand.miss : Brand.paid, big: true, top: true),
  ]);
}

Future<bool> confirmDelete(BuildContext c) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(tr('deleteAsk')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Brand.miss), onPressed: () => Navigator.pop(ctx, true), child: Text(tr('deleteQ'))),
      ],
    ),
  );
  return r == true;
}

/// Payment method (online / cash) and UTR. UTR is disabled for cash.
Widget payMethodRow(String mode, TextEditingController utr, ValueChanged<String> onMode, ValueChanged<String> onUtr) {
  return row2(
    DropdownButtonFormField<String>(
      value: mode,
      decoration: InputDecoration(labelText: tr('mode')),
      items: [DropdownMenuItem(value: 'online', child: Text(tr('online'))), DropdownMenuItem(value: 'cash', child: Text(tr('cash')))],
      onChanged: (v) => onMode(v ?? 'online'),
    ),
    field(utr, tr('utr'), type: TextInputType.number, enabled: mode != 'cash', onChanged: onUtr),
  );
}

/// Small card that shows how previous balance, this month's bill and payment add up.
Widget adjustCard(BuildContext c, double open, double bill, double paid) {
  final close = open + bill - paid;
  return Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Theme.of(c).colorScheme.primaryContainer.withOpacity(.45), borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('adjPreview'), style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      if (open != 0) kvRow(c, open > 0 ? tr('prevDue') : tr('advAdj'), open > 0 ? inr(open) : '-${inr(-open)}', vc: open > 0 ? Brand.miss : Brand.paid),
      kvRow(c, tr('total'), inr(bill)),
      kvRow(c, tr('paidL'), '-${inr(paid)}', vc: Brand.paid),
      kvRow(c, close > 0 ? tr('dueNext') : close < 0 ? tr('advNext') : tr('settled'), inr(close.abs()), vc: close > 0 ? Brand.miss : Brand.paid, big: true, top: true),
    ]),
  );
}


/// Paid? Yes (full amount due, worked out automatically) / No / Other amount.
Widget payChooser(BuildContext c, String value, double due, ValueChanged<String> onChanged, TextEditingController part, {ValueChanged<String>? onPart}) {
  final cs = Theme.of(c).colorScheme;
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(tr('paidQ'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
    const SizedBox(height: 6),
    SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 'yes', label: Text(tr('yes'))),
          ButtonSegment(value: 'no', label: Text(tr('no'))),
          ButtonSegment(value: 'part', label: Text(tr('otherAmt'))),
        ],
        selected: {value},
        onSelectionChanged: (s) => onChanged(s.first),
      ),
    ),
    if (value == 'yes') Padding(padding: const EdgeInsets.only(top: 6), child: Text('${tr('payingAuto')}: ${inr(due > 0 ? due : 0)}', style: const TextStyle(fontWeight: FontWeight.w700))),
    if (value == 'part') Padding(padding: const EdgeInsets.only(top: 8), child: field(part, tr('paidAmt'), type: numType, onChanged: onPart)),
  ]);
}

/// Amount paid for a chooser value. "Yes" pays everything due (previous balance plus this bill).
double paidFor(String choice, double due, TextEditingController part) {
  if (choice == 'yes') return due > 0 ? due : 0;
  if (choice == 'part') return double.tryParse(part.text) ?? 0;
  return 0;
}

/// Reads back which chooser value matches a saved entry.
String choiceOf(Map<String, dynamic> e, double due) {
  final p = nd(e['paid']);
  if (p <= 0) return 'no';
  return (p - due).abs() < 0.5 ? 'yes' : 'part';
}
