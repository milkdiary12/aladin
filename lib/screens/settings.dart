import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback onLock;
  const SettingsScreen({super.key, required this.onLock});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final name = TextEditingController(text: app.userName);
  late final lat = TextEditingController(text: '${nd(app.profile['lat'])}');
  late final lon = TextEditingController(text: '${nd(app.profile['lon'])}');
  final svName = TextEditingController();
  String svType = 'milk';
  String method = 'password';
  final secret = TextEditingController();
  final answer = TextEditingController();
  String question = 'q1';
  String recCode = '';

  static const svTypes = [['milk', 'svMilk'], ['rent', 'svRent'], ['elec', 'svElec'], ['gas', 'svGas'], ['loan', 'svLoan'], ['other', 'svOther']];

  Future<void> _backup() async {
    try {
      final d = await getTemporaryDirectory();
      final f = File('${d.path}/ALADIN_backup_${todayS()}.json');
      await f.writeAsString(app.backupJson());
      await Share.shareXFiles([XFile(f.path)], text: 'ALADIN+ backup');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _restore() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.any);
      if (r == null || r.files.single.path == null) return;
      final txt = await File(r.files.single.path!).readAsString();
      final ok = app.restoreJson(txt);
      if (mounted) {
        toast(context, ok ? tr('restored') : tr('badFile'));
        setState(() {
          name.text = app.userName;
        });
      }
    } catch (_) {
      if (mounted) toast(context, tr('badFile'));
    }
  }

  void _enableLock() {
    final p = secret.text, a = answer.text.trim();
    if (p.isEmpty || a.isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    if (method == 'pin' && !RegExp(r'^\d{4,6}$').hasMatch(p)) {
      toast(context, tr('pinBad'));
      return;
    }
    if (method != 'pin' && p.length < 4) {
      toast(context, tr('passBad'));
      return;
    }
    app.setLock(method, p, question, a);
    final code = app.newRecoveryCode();
    app.changed();
    secret.clear();
    answer.clear();
    setState(() => recCode = code);
    toast(context, tr('lockOn'));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final services = app.L('services');
    final lockLabel = method == 'pin' ? tr('pinL') : method == 'fp' ? tr('fpL') : tr('passL');
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('settings'), sub: tr('settingsSub')),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('profile')),
            field(name, tr('yourName'), onChanged: (v) {
              app.profile['name'] = v;
              app.changed();
            }),
            const SizedBox(height: 12),
            Text(tr('language'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              ChoiceChip(label: const Text('English'), selected: gLang == 'en', onSelected: (_) => app.setLang('en')),
              ChoiceChip(label: const Text('हिन्दी'), selected: gLang == 'hi', onSelected: (_) => app.setLang('hi')),
            ]),
            const SizedBox(height: 12),
            Text(tr('weatherCity'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            row2(field(lat, tr('lat'), type: numType, onChanged: (v) {
              app.profile['lat'] = double.tryParse(v) ?? app.profile['lat'];
              app.changed();
            }), field(lon, tr('lon'), type: numType, onChanged: (v) {
              app.profile['lon'] = double.tryParse(v) ?? app.profile['lon'];
              app.changed();
            })),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('services')),
            for (var i = 0; i < services.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sv(services[i]['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(tr(svTypes.firstWhere((t) => t[0] == services[i]['type'], orElse: () => svTypes.last)[1]), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ])),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(7)), child: Text(sv(services[i]['id']), style: const TextStyle(fontFamily: 'monospace', fontSize: 11))),
                  IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () {
                    (app.db['services'] as List).removeAt(i);
                    app.changed();
                    setState(() {});
                  }),
                ]),
              ),
            gap,
            row2(
                DropdownButtonFormField<String>(value: svType, isExpanded: true, decoration: InputDecoration(labelText: tr('service')), items: [for (final t in svTypes) DropdownMenuItem(value: t[0], child: Text(tr(t[1])))], onChanged: (v) => setState(() => svType = v ?? 'milk')),
                field(svName, tr('name'))),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              if (svName.text.trim().isEmpty) {
                toast(context, tr('fillAll'));
                return;
              }
              (app.db['services'] as List).add({'id': app.nextSvcId(), 'type': svType, 'name': svName.text.trim()});
              svName.clear();
              app.changed();
              setState(() {});
            }, child: Text(tr('add')))),
            const SizedBox(height: 6),
            Text(tr('svHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('exportBills')),
            Text(tr('exportHelp'), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
            gap,
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => showExport(context, 'all'), icon: const Icon(Icons.download_rounded), label: Text(tr('exportBills')))),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('protect')),
            kvRow(context, tr('appLock'), app.secOn ? tr('on') : tr('off'), vc: app.secOn ? Brand.paid : null),
            gap,
            if (!app.secOn) ...[
              DropdownButtonFormField<String>(
                  value: method,
                  decoration: InputDecoration(labelText: tr('method')),
                  items: [DropdownMenuItem(value: 'password', child: Text(tr('mPass'))), DropdownMenuItem(value: 'pin', child: Text(tr('mPin'))), DropdownMenuItem(value: 'fp', child: Text(tr('mFp')))],
                  onChanged: (v) => setState(() => method = v ?? 'password')),
              gap,
              field(secret, lockLabel, obscure: true, type: method == 'pin' ? TextInputType.number : TextInputType.text),
              gap,
              DropdownButtonFormField<String>(value: question, decoration: InputDecoration(labelText: tr('secQ')), items: [for (final q in const ['q1', 'q2', 'q3', 'q4']) DropdownMenuItem(value: q, child: Text(tr(q)))], onChanged: (v) => setState(() => question = v ?? 'q1')),
              gap,
              field(answer, tr('secA')),
              gap,
              SizedBox(width: double.infinity, child: FilledButton(onPressed: _enableLock, child: Text(tr('enableLock')))),
            ] else
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: widget.onLock, child: Text(tr('lockNow')))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () {
                  app.disableLock();
                  app.changed();
                  setState(() => recCode = '');
                  toast(context, tr('lockOffT'));
                }, child: Text(tr('disableLock')))),
              ]),
            if (recCode.isNotEmpty) ...[
              gap,
              Text(tr('recCode'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Brand.goldSoft, borderRadius: BorderRadius.circular(12)), child: SelectableText(recCode, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF7A4F00)))),
              const SizedBox(height: 6),
              Text(tr('recHelp'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ],
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('backup')),
            Text(tr('backupHelp'), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
            gap,
            Row(children: [
              Expanded(child: FilledButton(onPressed: _backup, child: Text(tr('backupNow')))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: _restore, child: Text(tr('restore')))),
            ]),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('darkMode')),
            Wrap(spacing: 6, children: [
              for (final t in const ['system', 'light', 'dark'])
                ChoiceChip(label: Text(t == 'system' ? 'Auto' : t == 'light' ? 'Light' : 'Dark'), selected: sv(app.profile['theme']) == t, onSelected: (_) {
                  app.profile['theme'] = t;
                  app.changed();
                }),
            ]),
          ])),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('about')),
            kvRow(context, tr('appVersion'), '1.0.0'),
            kvRow(context, tr('devBy'), 'Mr. Aditya Ji', top: true),
            kvRow(context, tr('tagline'), 'Tension Mukt Rho Janab, Aladin Hai Na', top: true),
          ])),
    ]);
  }
}
