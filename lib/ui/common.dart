import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../models.dart';
import '../store.dart';

AppStore get store => AppStore.I;
SchoolData get data => AppStore.I.data;

bool get isDesktop => Platform.isWindows || Platform.isLinux || Platform.isMacOS;

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? Colors.red.shade700 : null,
    duration: Duration(seconds: error ? 6 : 3),
  ));
}

Future<bool> confirm(BuildContext context, String title, String msg, {String ok = 'نعم', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Colors.red) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<void> showText(BuildContext context, String title, String text) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: SelectableText(text)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('حسنا'))],
      ),
    );

Future<String?> askText(BuildContext context, String title, {String initial = '', String? hint}) async {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('موافق')),
      ],
    ),
  );
}

/// حفظ ملف: على الحاسوب نافذة "حفظ باسم"، وعلى الهاتف حفظ ثم مشاركة
Future<void> saveBytes(BuildContext context, Uint8List bytes, String fileName, List<String> ext) async {
  try {
    if (isDesktop) {
      final p = await FilePicker.saveFile(
        dialogTitle: 'حفظ الملف',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ext,
        bytes: bytes,
      );
      if (p == null) return;
      var path = p;
      if (!ext.any((e) => path.toLowerCase().endsWith('.$e'))) path = '$path.${ext.first}';
      final f = File(path);
      if (!f.existsSync() || f.lengthSync() != bytes.length) await f.writeAsBytes(bytes);
      if (context.mounted) toast(context, 'تم الحفظ: $path');
    } else {
      String? p;
      try {
        p = await FilePicker.saveFile(
            dialogTitle: 'حفظ الملف', fileName: fileName, type: FileType.custom, allowedExtensions: ext, bytes: bytes);
      } catch (_) {
        p = null;
      }
      if (p != null) {
        if (context.mounted) toast(context, 'تم الحفظ');
        return;
      }
      // بديل: الحفظ في مجلد التطبيق ثم المشاركة
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/$fileName');
      await f.writeAsBytes(bytes);
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    }
  } catch (e) {
    if (context.mounted) toast(context, 'تعذر الحفظ: $e', error: true);
  }
}

Future<Uint8List?> pickBytes(List<String> ext) async {
  final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ext, withData: true);
  if (r == null || r.files.isEmpty) return null;
  final f = r.files.first;
  if (f.bytes != null) return f.bytes;
  if (f.path != null) return File(f.path!).readAsBytes();
  return null;
}

String stamp() {
  final n = DateTime.now();
  return '${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}';
}

/// اختيار الفصل الدراسي
class TermSelector extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const TermSelector({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final n = data.info.termCount;
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: [for (var t = 1; t <= n; t++) ButtonSegment(value: t, label: Text(data.info.termName(t)))],
      selected: {value.clamp(1, n)},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// قائمة منسدلة لاختيار القسم
class ClassDropdown extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  const ClassDropdown({super.key, required this.value, required this.onChanged, this.label = 'القسم'});
  @override
  Widget build(BuildContext context) {
    final cls = data.sortedClasses;
    return SizedBox(
      width: 200,
      child: DropdownButtonFormField<String>(
        value: cls.any((c) => c.id == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
        items: [
          for (final c in cls)
            DropdownMenuItem(value: c.id, child: Text('${c.name}  (${data.studentsOf(c.id).length})')),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

/// اختيار عدة أقسام
Future<List<String>?> pickClasses(BuildContext context, List<String> initial) async {
  final sel = {...initial};
  return showDialog<List<String>>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final cls = data.sortedClasses;
        final byLevel = <String, List<SchoolClass>>{};
        for (final k in cls) {
          byLevel.putIfAbsent(data.level(k.levelId)?.name ?? '', () => []).add(k);
        }
        return AlertDialog(
          title: const Text('اختيار الأقسام'),
          content: SizedBox(
            width: 420,
            child: ListView(shrinkWrap: true, children: [
              Wrap(spacing: 8, children: [
                ActionChip(label: const Text('الكل'), onPressed: () => set(() => sel.addAll(cls.map((e) => e.id)))),
                ActionChip(label: const Text('لا شيء'), onPressed: () => set(sel.clear)),
                for (final l in byLevel.keys)
                  ActionChip(
                      label: Text(l),
                      onPressed: () => set(() {
                            final ids = byLevel[l]!.map((e) => e.id);
                            if (ids.every(sel.contains)) {
                              sel.removeAll(ids);
                            } else {
                              sel.addAll(ids);
                            }
                          })),
              ]),
              const Divider(),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in cls)
                  FilterChip(
                    label: Text(k.name),
                    selected: sel.contains(k.id),
                    onSelected: (v) => set(() => v ? sel.add(k.id) : sel.remove(k.id)),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(c, cls.where((k) => sel.contains(k.id)).map((e) => e.id).toList()),
                child: Text('موافق (${sel.length})')),
          ],
        );
      },
    ),
  );
}

class EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyHint(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 64, color: Colors.grey),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.grey)),
          ]),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      );
}
