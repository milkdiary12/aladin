import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../i18n.dart';
import '../ui.dart';

/// Household notes and records: saved information with optional receipt or bill photo, searchable.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final title = TextEditingController(), text = TextEditingController(), q = TextEditingController();
  String? file;
  int? editId;

  void _reset() {
    title.clear();
    text.clear();
    file = null;
    editId = null;
  }

  Future<void> _pick() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final f = await File(x.path).copy('${dir.path}/note_${DateTime.now().millisecondsSinceEpoch}.jpg');
      setState(() => file = f.path);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  void _save() {
    if (title.text.trim().isEmpty) {
      toast(context, tr('fillAll'));
      return;
    }
    final list = app.db['notes'] as List;
    final row = {'id': editId ?? DateTime.now().millisecondsSinceEpoch, 'title': title.text.trim(), 'text': text.text.trim(), 'd': todayS(), 'file': file};
    final i = list.indexWhere((x) => (x as Map)['id'] == editId);
    if (editId != null && i >= 0) {
      row['d'] = (list[i] as Map)['d'];
      list[i] = row;
    } else {
      list.insert(0, row);
    }
    app.changed();
    toast(context, tr('saved'));
    setState(_reset);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = q.text.trim().toLowerCase();
    final list = app.L('notes').where((n) => s.isEmpty || sv(n['title']).toLowerCase().contains(s) || sv(n['text']).toLowerCase().contains(s)).toList();
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      pageTop(context, tr('notesRec'), sub: tr('notesSub')),
      card(context,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stitle(editId == null ? tr('addNote') : tr('editEntry')),
            field(title, tr('noteTitle')),
            gap,
            field(text, tr('note'), lines: 4),
            gap,
            OutlinedButton.icon(onPressed: _pick, icon: Icon(file == null ? Icons.attach_file : Icons.check_circle), label: Text(file == null ? tr('attachPhoto') : tr('billAttached'))),
            gap,
            Row(children: [
              if (editId != null) ...[OutlinedButton(onPressed: () => setState(_reset), child: Text(tr('cancel'))), const SizedBox(width: 10)],
              Expanded(child: FilledButton(onPressed: _save, child: Text(editId == null ? tr('add') : tr('update')))),
            ]),
          ])),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: field(q, tr('search'), onChanged: (_) => setState(() {}))),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(tr('nothing')))),
      for (final n in list)
        card(context,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(sv(n['title']), style: const TextStyle(fontWeight: FontWeight.w800))),
                Text(dLabel(sv(n['d'])), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => setState(() {
                      editId = ni(n['id']);
                      title.text = sv(n['title']);
                      text.text = sv(n['text']);
                      file = n['file'] as String?;
                    })),
                IconButton(icon: const Icon(Icons.delete_outline, size: 20, color: Brand.miss), onPressed: () async {
                  if (await confirmDelete(context)) {
                    (app.db['notes'] as List).removeWhere((x) => identical(x, n));
                    app.changed();
                    setState(_reset);
                  }
                }),
              ]),
              if (sv(n['text']).isNotEmpty) Text(sv(n['text'])),
              if (n['file'] != null)
                TextButton.icon(
                    onPressed: () => showDialog(context: context, builder: (_) => Dialog(child: Image.file(File(sv(n['file'])), errorBuilder: (c, e, s) => Padding(padding: const EdgeInsets.all(24), child: Text(tr('nothing')))))),
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: Text(tr('viewAttach'))),
            ])),
    ]);
  }
}
