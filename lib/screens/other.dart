import 'package:flutter/material.dart';
import '../data.dart';
import '../export.dart';
import '../i18n.dart';
import '../ui.dart';

class OtherScreen extends StatefulWidget {
  const OtherScreen({super.key});
  @override
  State<OtherScreen> createState() => _OtherScreenState();
}

class _OtherScreenState extends State<OtherScreen> {
  final name = TextEditingController();
  final amt = TextEditingController();
  final fn = <int, TextEditingController>{};
  final fv = <int, TextEditingController>{};

  TextEditingController _c(Map<int, TextEditingController> m, int i) => m.putIfAbsent(i, () => TextEditingController());

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final others = app.L('others');
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('other'), sub: tr('otherSub'), trailing: OutlinedButton(onPressed: () => showExport(context, 'other'), child: Text(tr('export')))),
      for (var i = 0; i < others.length; i++)
        card(context,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(sv(others[i]['n']), style: const TextStyle(fontWeight: FontWeight.w800))),
                Text(inr(nd(others[i]['a'])), style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(icon: const Icon(Icons.delete_outline, size: 20), onPressed: () {
                  (app.db['others'] as List).removeAt(i);
                  fn.clear();
                  fv.clear();
                  app.changed();
                  setState(() {});
                }),
              ]),
              for (final f in (others[i]['f'] as List)) kvRow(context, sv((f as List)[0]), sv(f[1]), top: true),
              gap,
              row2(field(_c(fn, i), tr('fieldName')), field(_c(fv, i), tr('fieldVal'))),
              const SizedBox(height: 8),
              Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(onPressed: () {
                    final k = _c(fn, i).text.trim();
                    if (k.isEmpty) {
                      toast(context, tr('fillAll'));
                      return;
                    }
                    (others[i]['f'] as List).add([k, _c(fv, i).text.trim().isEmpty ? '-' : _c(fv, i).text.trim()]);
                    _c(fn, i).clear();
                    _c(fv, i).clear();
                    app.changed();
                    setState(() {});
                  }, child: Text(tr('addField')))),
            ])),
      card(context,
          color: cs.surface,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(tr('newBoard')),
            row2(field(name, tr('boardName')), field(amt, tr('amountL'), type: numType)),
            gap,
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () {
              if (name.text.trim().isEmpty) {
                toast(context, tr('fillAll'));
                return;
              }
              (app.db['others'] as List).add({'n': name.text.trim(), 'a': double.tryParse(amt.text) ?? 0, 'f': []});
              name.clear();
              amt.clear();
              app.changed();
              setState(() {});
            }, child: Text(tr('add')))),
          ])),
    ]);
  }
}
