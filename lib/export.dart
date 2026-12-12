import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'data.dart';
import 'i18n.dart';
import 'ui.dart';

const exportMods = ['milk', 'rent', 'bijli', 'ghar', 'loan', 'other'];

class BillRow {
  final String label, value;
  final bool bold, line;
  BillRow(this.label, this.value, {this.bold = false, this.line = false});
}

/// One bill: title, vendor, buyer, details and a footer line (added when drawn).
class Section {
  final String module;
  final String title;
  final String period;
  final String vendor;
  final String buyer;
  final List<BillRow> rows;
  Section(this.module, this.title, this.period, this.vendor, this.buyer, this.rows);
}

String _billTitle(String mod) => '${tr(mod == 'loan' ? 'loan' : mod)} ${tr('billWord')}';
String get _brand => tr('billBrand');
String _dash(String s) => s.trim().isEmpty ? '-' : s;

List<BillRow> _balanceRows(Bal x, bool carry, {String mode = ''}) {
  final r = <BillRow>[];
  if (carry && x.open != 0) r.add(BillRow(x.open > 0 ? tr('sCarry') : tr('sAdv'), inr(x.open.abs())));
  r.add(BillRow(tr('sPaid'), '${inr(nd(x.e['paid']))}${payInfo(x.e)}'));
  if (carry) r.add(BillRow(x.close >= 0 ? tr('sDue') : tr('sAdv'), inr(x.close.abs()), bold: true, line: true));
  if (sv(x.e['note']).isNotEmpty) r.add(BillRow(tr('note'), sv(x.e['note'])));
  return r;
}

List<Section> buildSections(Set<String> mods, List<String> months, bool carry) {
  final out = <Section>[];
  final buyer = app.userName;
  for (final m in months) {
    if (mods.contains('milk')) {
      final s = app.milkMonth(m);
      if (s != null) {
        final c = app.milkChain(m);
        final rows = <BillRow>[
          BillRow(tr('days'), '${c.days}'),
          BillRow(tr('totalLitres'), '${num2(c.litres)} L × ₹${num2(c.price)}'),
          BillRow(tr('total'), inr(c.amt), bold: true, line: true),
        ];
        if (carry && c.open != 0) rows.add(BillRow(c.open > 0 ? tr('sCarry') : tr('sAdv'), inr(c.open.abs())));
        rows.add(BillRow(tr('sPaid'), '${inr(c.paid)}${payInfo(s)}'));
        if (carry) rows.add(BillRow(c.close >= 0 ? tr('sDue') : tr('sAdv'), inr(c.close.abs()), bold: true, line: true));
        if (sv(s['note']).isNotEmpty) rows.add(BillRow(tr('note'), sv(s['note'])));
        out.add(Section('milk', _billTitle('milk'), mLabel(m), _dash(app.svcName('milk')), buyer, rows));
      }
    }
    if (mods.contains('rent')) {
      for (final x in app.withBal(app.L('rent'), rentAmt)) {
        if (x.e['m'] != m) continue;
        final rows = <BillRow>[BillRow(tr('rent'), inr(x.amt), bold: true, line: true), ..._balanceRows(x, carry)];
        out.add(Section('rent', _billTitle('rent'), mLabel(m), _dash(app.svcName('rent')), buyer, rows));
      }
    }
  }
  if (mods.contains('bijli')) {
    for (final x in app.bijliBal()) {
      final rd = sv(x.e['rdate']);
      if (rd.length < 7 || !months.contains(rd.substring(0, 7))) continue;
      final ld = sv(x.e['ldate']);
      final u = nd(x.e['cur']) - nd(x.e['last']);
      final rows = <BillRow>[
        BillRow(tr('lastR'), '${num2(nd(x.e['last']))}${ld.isEmpty ? '' : ' (${dLabel(ld)})'}'),
        BillRow(tr('curR'), '${num2(nd(x.e['cur']))} (${dLabel(rd)})'),
        BillRow(tr('units'), '${num2(u)} × ₹${num2(nd(x.e['rate']))}'),
        if (nd(x.e['adj']) != 0) BillRow(tr('adj'), '${nd(x.e['adj']) > 0 ? '+' : ''}${inr(nd(x.e['adj']))}'),
        BillRow(tr('total'), inr(x.amt), bold: true, line: true),
        ..._balanceRows(x, carry),
      ];
      out.add(Section('bijli', _billTitle('bijli'), ld.isEmpty ? dLabel(rd) : '${dLabel(ld)} - ${dLabel(rd)}', _dash(app.svcName('elec')), buyer, rows));
    }
  }
  if (mods.contains('ghar')) {
    final items = app.L('groc').where((g) => months.contains(sv(g['d']).length >= 7 ? sv(g['d']).substring(0, 7) : '')).toList();
    final refs = app.refills.where((r) => months.contains(sv(r['d']).length >= 7 ? sv(r['d']).substring(0, 7) : '')).toList();
    if (items.isNotEmpty || refs.isNotEmpty) {
      double tot = 0;
      final rows = <BillRow>[];
      for (final g in items) {
        rows.add(BillRow('${g['i']} (${dLabel(sv(g['d']))})', inr(nd(g['a']))));
        tot += nd(g['a']);
      }
      for (final r in refs) {
        rows.add(BillRow('${tr('cylinder')} (${dLabel(sv(r['d']))})', nd(r['amt']) > 0 ? inr(nd(r['amt'])) : '-'));
        tot += nd(r['amt']);
      }
      rows.add(BillRow(tr('total'), inr(tot), bold: true, line: true));
      final shops = <String>{for (final g in items) sv(g['s'])}..removeWhere((e) => e.isEmpty);
      out.add(Section('ghar', _billTitle('ghar'), _rangeLabel(months), _dash(shops.join(', ')), buyer, rows));
    }
  }
  if (mods.contains('loan')) {
    final act = app.activeLoans;
    if (act.isNotEmpty) {
      double tot = 0;
      final rows = <BillRow>[];
      final lenders = <String>{};
      final cm = curM();
      for (final l in act) {
        if (sv(l['app']) != '-') lenders.add(sv(l['app']));
        double due = 0;
        for (var i = 0; i < instCount(l); i++) {
          if (instDate(l, i).startsWith(cm)) due += instAmt(l, i);
        }
        tot += due;
        if (isCredit(l)) {
          rows.add(BillRow('${l['name']} (${tr('typeCredit')})', due > 0 ? inr(due) : '-', bold: true));
          for (var i = 0; i < instCount(l); i++) {
            if (instStatus(l, i) != 'paid' && instStatus(l, i) != 'lapsed') {
              rows.add(BillRow('   ${tr('cycleDue')}', '${dLabel(instDate(l, i))} · ${inr(instAmt(l, i))}'));
              break;
            }
          }
        } else {
          rows.add(BillRow('${l['name']}${nd(l['amount']) > 0 ? ' (${inr(nd(l['amount']))})' : ''}', due > 0 ? inr(due) : '-', bold: true));
          rows.add(BillRow('   EMI ${loanPaid(l)}/${l['total']}', '${inr(nd(l['emi']))} · ${tr('lastDue')}: ${dLabel(lastEmiDate(l))}'));
          if (nd(l['extra']) > 0) rows.add(BillRow('   ${tr('extraCharges').replaceAll(RegExp(r' \(.*\)'), '')}', inr(nd(l['extra']))));
        }
      }
      rows.add(BillRow(tr('monthEmi'), inr(tot), bold: true, line: true));
      out.add(Section('loan', _billTitle('loan'), mLabel(cm), _dash(lenders.join(', ')), buyer, rows));
    }
  }
  if (mods.contains('other')) {
    final o = app.L('others');
    if (o.isNotEmpty) {
      final rows = <BillRow>[];
      for (final x in o) {
        rows.add(BillRow(sv(x['n']), inr(nd(x['a'])), bold: true));
        for (final f in (x['f'] as List)) {
          rows.add(BillRow('   ${(f as List)[0]}', '${f[1]}'));
        }
      }
      out.add(Section('other', _billTitle('other'), _rangeLabel(months), '-', buyer, rows));
    }
  }
  return out;
}

String _rangeLabel(List<String> months) => months.length == 1 ? mLabel(months.first) : '${mLabel(months.first)} - ${mLabel(months.last)}';

/// Plain text bill, also used for WhatsApp.
String whatsappText(List<Section> secs, List<String> months) {
  final b = StringBuffer();
  if (secs.isEmpty) b.writeln(tr('nothing'));
  for (var i = 0; i < secs.length; i++) {
    final s = secs[i];
    b.writeln('*${s.title.toUpperCase()}*');
    b.writeln('${tr('period')}: ${s.period}');
    b.writeln('${tr('vendorName')}: ${s.vendor}');
    b.writeln('${tr('buyerName')}: ${s.buyer}');
    b.writeln('──────────');
    for (final r in s.rows) {
      if (r.line) b.writeln('──────────');
      b.writeln(r.value.isEmpty ? r.label : '${r.label}: ${r.value}');
    }
    b.writeln('──────────');
    b.writeln('_${_brand}_');
    if (i < secs.length - 1) b.writeln('\n');
  }
  return b.toString().trimRight();
}

Future<File> _tmp(String name) async {
  final d = await getTemporaryDirectory();
  return File('${d.path}/$name');
}

String _stamp() {
  final n = DateTime.now();
  return '${n.year}${pad(n.month)}${pad(n.day)}_${pad(n.hour)}${pad(n.minute)}';
}

Future<File> buildTextFile(String text) async {
  final f = await _tmp('ALADIN_bill_${_stamp()}.txt');
  return f.writeAsString(text);
}

Future<File> buildPdf(List<Section> secs, List<String> months) async {
  pw.Font? base, bold, dev;
  try {
    base = await PdfGoogleFonts.notoSansRegular();
    bold = await PdfGoogleFonts.notoSansBold();
    dev = await PdfGoogleFonts.notoSansDevanagariRegular();
  } catch (_) {
    base = null;
  }
  final theme = base != null ? pw.ThemeData.withFont(base: base, bold: bold ?? base, fontFallback: dev != null ? [dev] : []) : pw.ThemeData.base();
  String clean(String s) => base == null ? s.replaceAll('₹', 'Rs. ').replaceAll('−', '-').replaceAll('·', '-').replaceAll('×', 'x') : s;
  final indigo = PdfColor.fromInt(0xFF3B2FA0);
  final doc = pw.Document(theme: theme);
  pw.Widget kv(String l, String v, {bool b = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(flex: 5, child: pw.Text(clean(l), style: pw.TextStyle(fontSize: 11.5, fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal))),
          pw.Expanded(flex: 5, child: pw.Text(clean(v), textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 11.5, fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal))),
        ]),
      );
  if (secs.isEmpty) {
    doc.addPage(pw.Page(build: (c) => pw.Text(clean(tr('nothing')))));
  }
  for (final s in secs) {
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (c) => pw.Center(child: pw.Text(clean(_brand), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
      build: (c) => [
        pw.Text(clean(s.title), style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: indigo)),
        pw.Container(height: 2, color: indigo, margin: const pw.EdgeInsets.only(top: 6, bottom: 12)),
        kv(tr('vendorName'), s.vendor),
        kv(tr('buyerName'), s.buyer),
        kv(tr('period'), s.period),
        pw.SizedBox(height: 8),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500)),
          child: pw.Column(children: [
            for (final r in s.rows) ...[
              if (r.line) pw.Divider(color: PdfColors.grey400, height: 8),
              kv(r.label, r.value, b: r.bold),
            ],
          ]),
        ),
      ],
    ));
  }
  final f = await _tmp('ALADIN_bill_${_stamp()}.pdf');
  return f.writeAsBytes(await doc.save());
}

Future<File> buildPng(List<Section> secs, List<String> months) async {
  const w = 1080.0, m0 = 56.0;
  TextPainter tp(String s, double size, Color c, {FontWeight fw = FontWeight.w400, double? maxW, TextAlign al = TextAlign.left}) =>
      TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: c, fontWeight: fw, height: 1.3)), textDirection: TextDirection.ltr, textAlign: al)..layout(maxWidth: maxW ?? w - m0 * 2);
  const ink = Color(0xFF1C1B2E), grey = Color(0xFF6B6A80);
  final list = secs.isEmpty ? [Section('', tr('nothing'), '', '-', app.userName, [])] : secs;

  // measure
  final heights = <double>[];
  final painters = <List<List<TextPainter>>>[];
  for (final s in list) {
    final head = <TextPainter>[tp(s.title, 52, Brand.indigo, fw: FontWeight.w800)];
    final info = [
      [tp('${tr('vendorName')}', 26, grey, maxW: 300), tp(s.vendor, 26, ink, fw: FontWeight.w600, maxW: w - m0 * 2 - 320)],
      [tp('${tr('buyerName')}', 26, grey, maxW: 300), tp(s.buyer, 26, ink, fw: FontWeight.w600, maxW: w - m0 * 2 - 320)],
      if (s.period.isNotEmpty) [tp(tr('period'), 26, grey, maxW: 300), tp(s.period, 26, ink, fw: FontWeight.w600, maxW: w - m0 * 2 - 320)],
    ];
    final rows = [
      for (final r in s.rows) [tp(r.label, 27, ink, fw: r.bold ? FontWeight.w800 : FontWeight.w400, maxW: 500), tp(r.value, 27, ink, fw: r.bold ? FontWeight.w800 : FontWeight.w500, maxW: 420, al: TextAlign.right)],
    ];
    final foot = tp(_brand, 20, grey, maxW: w - m0 * 2, al: TextAlign.center);
    painters.add([head, ...info, ...rows, [foot]]);
    var h = 40 + head.first.height + 24;
    for (final r in info) {
      h += (r[0].height > r[1].height ? r[0].height : r[1].height) + 8;
    }
    h += 24;
    for (final r in rows) {
      h += (r[0].height > r[1].height ? r[0].height : r[1].height) + 12 + (s.rows[rows.indexOf(r)].line ? 14 : 0);
    }
    h += 30 + foot.height + 40;
    heights.add(h);
  }
  final total = heights.fold<double>(0, (a, b) => a + b);
  final rec = ui.PictureRecorder();
  final cv = Canvas(rec, Rect.fromLTWH(0, 0, w, total));
  var y0 = 0.0;
  for (var k = 0; k < list.length; k++) {
    final s = list[k];
    final ps = painters[k];
    final h = heights[k];
    cv.drawRect(Rect.fromLTWH(0, y0, w, h), Paint()..color = Colors.white);
    var y = y0 + 40;
    final head = ps[0][0];
    head.paint(cv, Offset(m0, y));
    y += head.height + 8;
    cv.drawRect(Rect.fromLTWH(m0, y, w - m0 * 2, 4), Paint()..color = Brand.indigo);
    y += 16;
    final infoN = s.period.isNotEmpty ? 3 : 2;
    for (var i = 0; i < infoN; i++) {
      final r = ps[1 + i];
      r[0].paint(cv, Offset(m0, y));
      r[1].paint(cv, Offset(m0 + 320, y));
      y += (r[0].height > r[1].height ? r[0].height : r[1].height) + 8;
    }
    y += 12;
    final boxTop = y;
    y += 16;
    for (var i = 0; i < s.rows.length; i++) {
      final r = ps[1 + infoN + i];
      if (s.rows[i].line) {
        cv.drawLine(Offset(m0 + 20, y), Offset(w - m0 - 20, y), Paint()..color = const Color(0xFFCFCDDD));
        y += 14;
      }
      r[0].paint(cv, Offset(m0 + 20, y));
      r[1].paint(cv, Offset(w - m0 - 20 - 420, y));
      y += (r[0].height > r[1].height ? r[0].height : r[1].height) + 12;
    }
    y += 4;
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(m0, boxTop, w - m0 * 2, y - boxTop), const Radius.circular(14)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFB9B6CC));
    final foot = ps.last[0];
    foot.paint(cv, Offset(m0, y + 30));
    if (k < list.length - 1) cv.drawRect(Rect.fromLTWH(0, y0 + h - 10, w, 10), Paint()..color = const Color(0xFFE4E2EE));
    y0 += h;
  }
  final img = await rec.endRecording().toImage(w.toInt(), total.ceil());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = await _tmp('ALADIN_bill_${_stamp()}.png');
  return f.writeAsBytes(bytes!.buffer.asUint8List());
}

// ---------- bottom sheet ----------
void showExport(BuildContext context, String mod) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ExportSheet(initial: mod == 'all' ? exportMods.toSet() : {mod}),
  );
}

class ExportSheet extends StatefulWidget {
  final Set<String> initial;
  const ExportSheet({super.key, required this.initial});
  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  late Set<String> mods = {...widget.initial};
  int range = 0; // 0 this month, 1 last 3, 2 custom
  String from = addM(curM(), -2), to = curM();
  String fmt = 'text';
  bool carry = true;
  bool busy = false;

  List<String> get months {
    if (range == 0) return [curM()];
    if (range == 1) return monthsBetween(addM(curM(), -2), curM());
    return from.compareTo(to) <= 0 ? monthsBetween(from, to) : monthsBetween(to, from);
  }

  Future<File> _file(List<Section> secs) {
    if (fmt == 'pdf') return buildPdf(secs, months);
    if (fmt == 'image') return buildPng(secs, months);
    return buildTextFile(whatsappText(secs, months));
  }

  Future<void> _run(bool whatsapp) async {
    setState(() => busy = true);
    try {
      final secs = buildSections(mods, months, carry);
      final text = whatsappText(secs, months);
      if (whatsapp && fmt == 'text') {
        final uri = Uri.parse('whatsapp://send?text=${Uri.encodeComponent(text)}');
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
        if (!ok) await Share.share(text);
      } else {
        final f = await _file(secs);
        await Share.shareXFiles([XFile(f.path)], text: whatsapp ? null : 'ALADIN+');
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final secs = buildSections(mods, months, carry);
    final ranges = [tr('thisM'), tr('last3'), tr('custom')];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('exportBills'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          Text(tr('exSub'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          Text(tr('whatNeed'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            FilterChip(
                label: Text(tr('everything')),
                selected: mods.length == exportMods.length,
                onSelected: (_) => setState(() => mods = mods.length == exportMods.length ? {'milk'} : exportMods.toSet())),
            for (final m in exportMods)
              FilterChip(
                  label: Text(tr(m)),
                  selected: mods.contains(m),
                  onSelected: (v) => setState(() {
                        if (v) {
                          mods.add(m);
                        } else if (mods.length > 1) {
                          mods.remove(m);
                        }
                      })),
          ]),
          const SizedBox(height: 12),
          Text(tr('whichMonth'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [for (var i = 0; i < 3; i++) ChoiceChip(label: Text(ranges[i]), selected: range == i, onSelected: (_) => setState(() => range = i))]),
          if (range == 2) ...[
            const SizedBox(height: 10),
            row2(MonthDropdown(label: tr('fromM'), value: from, onChanged: (v) => setState(() => from = v)), MonthDropdown(label: tr('toM'), value: to, onChanged: (v) => setState(() => to = v))),
          ],
          const SizedBox(height: 12),
          Text(tr('format'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            for (final f in const [['pdf', 'PDF'], ['image', 'Image'], ['text', 'Text']]) ChoiceChip(label: Text(f[1]), selected: fmt == f[0], onSelected: (_) => setState(() => fmt = f[0])),
          ]),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: carry, onChanged: (v) => setState(() => carry = v ?? true), title: Text(tr('carryOpt'), style: const TextStyle(fontSize: 13.5))),
          Text(tr('preview'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 200),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFDCF8C6), borderRadius: BorderRadius.circular(14)),
            child: SingleChildScrollView(child: Text(whatsappText(secs, months), style: const TextStyle(color: Color(0xFF1A1A1A), fontSize: 12.5, height: 1.45))),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1FA855)), onPressed: busy ? null : () => _run(true), child: Text(tr('sendWa')))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: busy ? null : () => _run(false), child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(tr('save')))),
          ]),
        ]),
      ),
    );
  }
}
