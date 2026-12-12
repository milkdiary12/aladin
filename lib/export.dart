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
const _emoji = {'milk': '🥛', 'rent': '🏠', 'bijli': '⚡', 'ghar': '🛒', 'loan': '💳', 'other': '📌'};

class Section {
  final String module;
  final String title;
  final List<String> lines;
  Section(this.module, this.title, this.lines);
}

List<Section> buildSections(Set<String> mods, List<String> months, bool carry) {
  final out = <Section>[];
  for (final m in months) {
    if (mods.contains('milk')) {
      final s = app.milkMonth(m);
      if (s != null) {
        final c = app.milkChain(m);
        final lines = <String>['${c.days} ${tr('days')}, ${num2(c.litres)} L × ₹${num2(c.price)} = ${inr(c.amt)}'];
        if (carry && c.open != 0) lines.add('${c.open > 0 ? tr('sCarry') : tr('sAdv')}: ${inr(c.open.abs())}');
        var pl = '${tr('sPaid')}: ${inr(c.paid)}';
        final extra = <String>[];
        if (sv(s['date']).isNotEmpty) extra.add(dLabel(sv(s['date'])));
        extra.add(s['mode'] == 'cash' ? tr('cash') : tr('online'));
        if (sv(s['utr']).isNotEmpty) extra.add('UTR ${s['utr']}');
        if (c.paid > 0) pl += ' (${extra.join(', ')})';
        lines.add(pl);
        if (carry) lines.add('${c.close >= 0 ? tr('sDue') : tr('sAdv')}: ${inr(c.close.abs())}');
        if (sv(s['note']).isNotEmpty) lines.add('${tr('note')}: ${s['note']}');
        out.add(Section('milk', '${tr('milk')} · ${mLabel(m)} (${app.svcName('milk')})', lines));
      }
    }
    if (mods.contains('rent')) {
      for (final x in app.withBal(app.L('rent'), rentAmt)) {
        if (x.e['m'] != m) continue;
        final lines = <String>['${tr('rentAmt')} ${inr(x.amt)}'];
        if (carry && x.open != 0) lines.add('${x.open > 0 ? tr('sCarry') : tr('sAdv')}: ${inr(x.open.abs())}');
        lines.add('${tr('sPaid')}: ${inr(nd(x.e['paid']))}${sv(x.e['date']).isEmpty ? '' : ' (${dLabel(sv(x.e['date']))})'}');
        if (carry) lines.add('${x.close >= 0 ? tr('sDue') : tr('sAdv')}: ${inr(x.close.abs())}');
        if (sv(x.e['note']).isNotEmpty) lines.add('${tr('note')}: ${x.e['note']}');
        out.add(Section('rent', '${tr('rent')} · ${mLabel(m)} (${app.svcName('rent')})', lines));
      }
    }
    if (mods.contains('bijli')) {
      for (final x in app.withBal(app.L('bijli'), bijliAmt)) {
        if (x.e['m'] != m) continue;
        final u = nd(x.e['cur']) - nd(x.e['last']);
        final lines = <String>['${num2(nd(x.e['cur']))} − ${num2(nd(x.e['last']))} = ${num2(u)} ${tr('units')} × ₹${num2(nd(x.e['rate']))}'];
        if (nd(x.e['adj']) != 0) lines.add('${tr('adj')}: ${nd(x.e['adj']) > 0 ? '+' : ''}${inr(nd(x.e['adj']))}');
        lines.add('${tr('total')}: ${inr(x.amt)}');
        if (carry && x.open != 0) lines.add('${x.open > 0 ? tr('sCarry') : tr('sAdv')}: ${inr(x.open.abs())}');
        lines.add('${tr('sPaid')}: ${inr(nd(x.e['paid']))}${sv(x.e['date']).isEmpty ? '' : ' (${dLabel(sv(x.e['date']))})'}');
        if (carry) lines.add('${x.close >= 0 ? tr('sDue') : tr('sAdv')}: ${inr(x.close.abs())}');
        if (sv(x.e['note']).isNotEmpty) lines.add('${tr('note')}: ${x.e['note']}');
        out.add(Section('bijli', '${tr('bijli')} · ${mLabel(m)}', lines));
      }
    }
  }
  if (mods.contains('ghar')) {
    final items = app.L('groc').where((g) => months.contains(sv(g['d']).length >= 7 ? sv(g['d']).substring(0, 7) : '')).toList();
    final more = app.L('more');
    if (items.isNotEmpty || more.isNotEmpty) {
      final lines = <String>[
        for (final g in items) '${g['i']} (${g['s']}, ${dLabel(sv(g['d']))}): ${inr(nd(g['a']))}',
        for (final x in more) '${x['n']}: ${inr(nd(x['a']))}',
      ];
      double tot = 0;
      for (final g in items) {
        tot += nd(g['a']);
      }
      for (final x in more) {
        tot += nd(x['a']);
      }
      lines.add('${tr('total')}: ${inr(tot)}');
      out.add(Section('ghar', tr('ghar'), lines));
    }
  }
  if (mods.contains('loan')) {
    final act = app.activeLoans;
    if (act.isNotEmpty) {
      double tot = 0;
      final lines = <String>[];
      for (final l in act) {
        tot += nd(l['emi']);
        lines.add('${l['name']} (${l['app']}, ${l['no']}): ${inr(nd(l['emi']))} · ${l['paidN']}/${l['total']}');
      }
      lines.add('${tr('monthEmi')}: ${inr(tot)}');
      out.add(Section('loan', tr('loans'), lines));
    }
  }
  if (mods.contains('other')) {
    final o = app.L('others');
    if (o.isNotEmpty) {
      final lines = <String>[];
      for (final x in o) {
        lines.add('${x['n']}: ${inr(nd(x['a']))}');
        for (final f in (x['f'] as List)) {
          lines.add('   ${(f as List)[0]}: ${f[1]}');
        }
      }
      out.add(Section('other', tr('other'), lines));
    }
  }
  return out;
}

String _rangeLabel(List<String> months) => months.length == 1 ? mLabel(months.first) : '${mLabel(months.first)} - ${mLabel(months.last)}';

String whatsappText(List<Section> secs, List<String> months) {
  final b = StringBuffer('*ALADIN+*\n📅 ${_rangeLabel(months)}\n━━━━━━━━━━\n');
  if (secs.isEmpty) b.writeln(tr('nothing'));
  for (var i = 0; i < secs.length; i++) {
    final s = secs[i];
    b.writeln('${_emoji[s.module]} *${s.title}*');
    for (final l in s.lines) {
      b.writeln(l);
    }
    if (i < secs.length - 1) b.writeln('──────────');
  }
  b.write('━━━━━━━━━━\n_ALADIN+ · Tension Mukt Rho Janab, Aladin Hai Na_');
  return b.toString();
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
  String clean(String s) => base == null ? s.replaceAll('₹', 'Rs. ').replaceAll('−', '-').replaceAll('·', '-') : s;
  final indigo = PdfColor.fromInt(0xFF3B2FA0);
  final gold = PdfColor.fromInt(0xFFF2A516);
  final doc = pw.Document(theme: theme);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    footer: (c) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('ALADIN+ · ${c.pageNumber}/${c.pagesCount}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600))),
    build: (c) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(color: indigo, borderRadius: pw.BorderRadius.all(pw.Radius.circular(12))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('ALADIN+', style: pw.TextStyle(color: PdfColors.white, fontSize: 24, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(clean(_rangeLabel(months)), style: const pw.TextStyle(color: PdfColors.white, fontSize: 12)),
          pw.Text(clean(app.userName), style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 10)),
        ]),
      ),
      pw.SizedBox(height: 14),
      if (secs.isEmpty) pw.Text(clean(tr('nothing'))),
      for (final s in secs)
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(clean(s.title), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: indigo)),
            pw.Container(height: 2, width: 36, color: gold, margin: const pw.EdgeInsets.symmetric(vertical: 6)),
            for (final l in s.lines) pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2), child: pw.Text(clean(l), style: const pw.TextStyle(fontSize: 11))),
          ]),
        ),
      pw.SizedBox(height: 8),
      pw.Text('Tension Mukt Rho Janab, Aladin Hai Na', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
    ],
  ));
  final f = await _tmp('ALADIN_bill_${_stamp()}.pdf');
  return f.writeAsBytes(await doc.save());
}

Future<File> buildPng(List<Section> secs, List<String> months) async {
  const w = 1080.0, pad0 = 48.0;
  TextPainter tp(String s, double size, Color c, {FontWeight fw = FontWeight.w400}) =>
      TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: c, fontWeight: fw, height: 1.35)), textDirection: TextDirection.ltr)..layout(maxWidth: w - pad0 * 4);
  final head1 = tp('ALADIN+', 56, Colors.white, fw: FontWeight.w800);
  final head2 = tp(_rangeLabel(months), 30, Colors.white);
  final head3 = tp(app.userName, 24, const Color(0xFFD9D4FF));
  final blocks = <List<TextPainter>>[];
  for (final s in secs) {
    blocks.add([tp(s.title, 34, Brand.indigo, fw: FontWeight.w800), for (final l in s.lines) tp(l, 28, const Color(0xFF1C1B2E))]);
  }
  final headH = 40 + head1.height + head2.height + head3.height + 40;
  double total = headH + 30;
  for (final b in blocks) {
    total += 36 + b.fold<double>(0, (a, t) => a + t.height + 8) + 24 + 18;
  }
  final foot = tp('Tension Mukt Rho Janab, Aladin Hai Na', 22, const Color(0xFF6B6A80));
  total += foot.height + 40;
  final rec = ui.PictureRecorder();
  final cv = Canvas(rec, Rect.fromLTWH(0, 0, w, total));
  cv.drawRect(Rect.fromLTWH(0, 0, w, total), Paint()..color = const Color(0xFFF4F3F8));
  cv.drawRRect(
      RRect.fromRectAndCorners(Rect.fromLTWH(0, 0, w, headH), bottomLeft: const Radius.circular(48), bottomRight: const Radius.circular(48)),
      Paint()..shader = const LinearGradient(colors: [Color(0xFF2A1F86), Color(0xFF5B4BE0)]).createShader(Rect.fromLTWH(0, 0, w, headH)));
  var y = 40.0;
  head1.paint(cv, Offset(pad0 * 2, y));
  y += head1.height;
  head2.paint(cv, Offset(pad0 * 2, y));
  y += head2.height;
  head3.paint(cv, Offset(pad0 * 2, y));
  y = headH + 30;
  for (final b in blocks) {
    final bh = 36 + b.fold<double>(0, (a, t) => a + t.height + 8) + 24;
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(pad0, y, w - pad0 * 2, bh), const Radius.circular(28)), Paint()..color = Colors.white);
    cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(pad0, y, w - pad0 * 2, bh), const Radius.circular(28)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFE4E2EE));
    var yy = y + 28;
    for (var i = 0; i < b.length; i++) {
      b[i].paint(cv, Offset(pad0 * 2, yy));
      yy += b[i].height + 8;
      if (i == 0) {
        cv.drawRect(Rect.fromLTWH(pad0 * 2, yy - 4, 70, 5), Paint()..color = Brand.gold);
        yy += 8;
      }
    }
    y += bh + 18;
  }
  foot.paint(cv, Offset((w - foot.width) / 2, y + 10));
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
