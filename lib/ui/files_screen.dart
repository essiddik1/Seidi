import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../defaults.dart';
import '../excel_io.dart';
import '../models.dart';
import 'common.dart';

class FilesScreen extends StatefulWidget {
  final bool welcome;
  const FilesScreen({super.key, this.welcome = false});
  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  Future<void> _new() async {
    final name = TextEditingController(text: 'مدرسة');
    final year = TextEditingController(text: '2025-2026');
    var type = SchoolType.both;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('ملف سنة دراسية جديد'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم المدرسة')),
              const SizedBox(height: 8),
              TextField(controller: year, decoration: const InputDecoration(labelText: 'السنة الدراسية')),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerRight, child: Text('نوع المؤسسة (لإنشاء المستويات والمواد تلقائيا):')),
              RadioListTile(value: SchoolType.primary, groupValue: type, onChanged: (v) => set(() => type = v!), title: const Text('ابتدائية (1AF - 6AF)')),
              RadioListTile(value: SchoolType.secondary, groupValue: type, onChanged: (v) => set(() => type = v!), title: const Text('إعدادية وثانوية (1AS - 7D)')),
              RadioListTile(value: SchoolType.both, groupValue: type, onChanged: (v) => set(() => type = v!), title: const Text('مجمع مدارس (الكل)')),
              RadioListTile(value: SchoolType.empty, groupValue: type, onChanged: (v) => set(() => type = v!), title: const Text('فارغ (أنشئ كل شيء بنفسك)')),
              const Text('يمكن تعديل كل المستويات والمواد والضوارب لاحقا.', style: TextStyle(color: Colors.grey)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إنشاء')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await store.createNew(type, name.text.trim(), year.text.trim());
      if (mounted) setState(() {});
    }
  }

  Future<void> _importSeidi() async {
    final b = await pickBytes(['seidi', 'json']);
    if (b == null) return;
    try {
      final j = jsonDecode(utf8.decode(b));
      if (j is! Map || j['app'] != 'seidi') throw 'الملف ليس ملف سيدي';
      await store.adopt(SchoolData.fromJson(Map<String, dynamic>.from(j)));
      if (mounted) toast(context, 'تم فتح النسخة الاحتياطية');
    } catch (e) {
      if (mounted) toast(context, 'تعذر الاستيراد: $e', error: true);
    }
  }

  Future<void> _importExcelFull() async {
    final b = await pickBytes(['xlsx']);
    if (b == null) return;
    try {
      final d = ExcelIO.importFull(b);
      await store.adopt(d);
      if (mounted) toast(context, 'تم استيراد النسخة الكاملة من Excel إلى ملف جديد');
    } catch (e) {
      if (mounted) toast(context, 'تعذر الاستيراد: $e', error: true);
    }
  }

  Future<void> _newYear() async {
    final y = await askText(context, 'سنة دراسية جديدة',
        hint: 'مثال: 2026-2027', initial: _nextYear(data.info.schoolYear));
    if (y == null || y.trim().isEmpty) return;
    if (!mounted) return;
    final keep = await confirm(context, 'التلاميذ',
        'هل تريد نسخ التلاميذ والأقسام إلى السنة الجديدة؟ (يمكنك بعدها نقلهم إلى أقسامهم الجديدة)\n'
        'الإعدادات والمواد تنسخ دائما. الدرجات لا تنسخ.',
        ok: 'نعم، انسخ التلاميذ');
    await store.newYearFrom(y.trim(), keepStudents: keep);
    if (mounted) toast(context, 'تم إنشاء ملف السنة ${y.trim()}');
  }

  String _nextYear(String y) {
    final m = RegExp(r'(\d{4})\D+(\d{4})').firstMatch(y);
    if (m == null) return '';
    return '${int.parse(m.group(1)!) + 1}-${int.parse(m.group(2)!) + 1}';
  }

  @override
  Widget build(BuildContext context) {
    final files = store.listFiles();
    final cur = store.currentFile;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (widget.welcome) ...[
        const SizedBox(height: 24),
        Icon(Icons.school, size: 72, color: Theme.of(context).colorScheme.primary),
        Text('سيدي', textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
        const Text('برنامج إعداد كشوف الدرجات والتقارير المدرسية — يعمل بدون إنترنت',
            textAlign: TextAlign.center),
        const SizedBox(height: 24),
      ],
      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        FilledButton.icon(onPressed: _new, icon: const Icon(Icons.add), label: const Text('ملف سنة دراسية جديد')),
        OutlinedButton.icon(
            onPressed: _importSeidi, icon: const Icon(Icons.restore), label: const Text('فتح نسخة احتياطية (.seidi)')),
        OutlinedButton.icon(
            onPressed: _importExcelFull,
            icon: const Icon(Icons.table_view),
            label: const Text('استيراد نسخة كاملة من Excel')),
        if (cur != null) ...[
          OutlinedButton.icon(
            onPressed: () async {
              await store.saveNow();
              if (!context.mounted) return;
              await saveBytes(context, utf8.encode(store.toJsonString()),
                  'سيدي_${data.info.schoolYear}_${stamp()}.seidi', ['seidi']);
            },
            icon: const Icon(Icons.backup_outlined),
            label: const Text('حفظ نسخة احتياطية'),
          ),
          OutlinedButton.icon(
              onPressed: _newYear, icon: const Icon(Icons.next_plan_outlined), label: const Text('بدء سنة دراسية جديدة')),
        ],
      ]),
      const SectionTitle('الملفات المحفوظة على هذا الجهاز'),
      if (files.isEmpty) const EmptyHint(Icons.folder_off_outlined, 'لا توجد ملفات بعد. أنشئ ملفا جديدا.'),
      for (final f in files)
        Card(
          color: cur?.path == f.file.path ? Theme.of(context).colorScheme.primaryContainer : null,
          child: ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(f.title),
            subtitle: Text('${f.file.uri.pathSegments.last} — آخر تعديل: ${f.modified.toString().substring(0, 16)}'),
            onTap: () async {
              try {
                await store.saveNow();
                await store.open(f.file);
              } catch (e) {
                if (context.mounted) toast(context, '$e', error: true);
              }
              setState(() {});
            },
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'del') {
                  if (await confirm(context, 'حذف الملف', 'سيتم حذف "${f.title}" نهائيا من هذا الجهاز. هل أنت متأكد؟',
                      danger: true, ok: 'حذف')) {
                    store.deleteFile(f.file);
                    setState(() {});
                  }
                }
                if (v == 'bak') {
                  final bak = File('${f.file.path}.bak');
                  if (!bak.existsSync()) {
                    if (context.mounted) toast(context, 'لا توجد نسخة سابقة', error: true);
                    return;
                  }
                  if (!context.mounted) return;
                  if (await confirm(context, 'استرجاع', 'استرجاع آخر نسخة محفوظة قبل آخر تعديل؟')) {
                    await bak.copy(f.file.path);
                    await store.open(f.file);
                  }
                }
              },
              itemBuilder: (c) => const [
                PopupMenuItem(value: 'bak', child: Text('استرجاع النسخة السابقة')),
                PopupMenuItem(value: 'del', child: Text('حذف')),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      Text('مكان الحفظ: ${store.dir.path}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
      if (cur != null)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
              onPressed: store.closeFile, icon: const Icon(Icons.close), label: const Text('إغلاق الملف الحالي')),
        ),
    ]);
  }
}
