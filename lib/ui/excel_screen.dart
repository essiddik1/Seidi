import 'package:flutter/material.dart';

import '../excel_io.dart';
import 'common.dart';

class ExcelScreen extends StatefulWidget {
  const ExcelScreen({super.key});
  @override
  State<ExcelScreen> createState() => _ExcelScreenState();
}

class _ExcelScreenState extends State<ExcelScreen> {
  List<String> classIds = [];
  Set<String> subjectIds = {};
  late int term;
  bool busy = false;

  // خيارات الاستيراد من Access
  bool accCompByIndex = true;
  bool accDevByIndex = false;
  late int accTerm;

  @override
  void initState() {
    super.initState();
    term = store.term;
    accTerm = store.term;
    classIds = data.sortedClasses.map((e) => e.id).toList();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) toast(context, 'خطأ: $e', error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  ExcelIO get io => ExcelIO(data);

  Widget _card(String title, IconData icon, String desc, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
            ]),
            const SizedBox(height: 4),
            Text(desc, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: children),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final names = classIds.map((id) => data.klass(id)?.name).whereType<String>().join('، ');
    final allSubjects = <String, String>{};
    for (final cid in classIds) {
      final lv = data.level(data.klass(cid)?.levelId ?? '');
      for (final ls in lv?.subjects ?? []) {
        final s = data.subject(ls.subjectId);
        if (s != null) allSubjects[s.id] = s.nameAr;
      }
    }
    final y = data.info.schoolYear;
    return Stack(children: [
      ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('الأقسام: ', style: TextStyle(fontWeight: FontWeight.bold)),
                Expanded(child: Text(names.isEmpty ? '-' : names)),
                OutlinedButton(
                  onPressed: () async {
                    final r = await pickClasses(context, classIds);
                    if (r != null) setState(() => classIds = r);
                  },
                  child: const Text('اختيار'),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                const Text('الفصل: ', style: TextStyle(fontWeight: FontWeight.bold)),
                TermSelector(value: term, onChanged: (t) => setState(() => term = t)),
              ]),
            ]),
          ),
        ),
        _card(
          'قوالب الأساتذة',
          Icons.assignment_outlined,
          '1) صدّر قالبا لكل أستاذ (ورقة لكل قسم ومادة) 2) يملأ الأستاذ الدرجات في Excel '
              '3) استورد الملف المعبأ فتدخل الدرجات تلقائيا. الخانات الفارغة لا تمسح الدرجات الموجودة.',
          [
            SizedBox(
              width: double.infinity,
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                const Text('المواد (بدون اختيار = كل المواد):  '),
                for (final e in allSubjects.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: subjectIds.contains(e.key),
                    onSelected: (v) => setState(() => v ? subjectIds.add(e.key) : subjectIds.remove(e.key)),
                  ),
              ]),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('تصدير قالب للأساتذة'),
              onPressed: classIds.isEmpty
                  ? null
                  : () => _run(() async {
                        final b = io.teacherTemplate(classIds, subjectIds.toList(), term);
                        final subj = subjectIds.length == 1 ? '_${data.subject(subjectIds.first)?.code}' : '';
                        final cls = classIds.length == 1 ? '_${data.klass(classIds.first)?.name}' : '';
                        await saveBytes(context, b, 'قالب_الدرجات$cls${subj}_ف$term.xlsx', ['xlsx']);
                      }),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.upload),
              label: const Text('استيراد قالب معبأ'),
              onPressed: () => _run(() async {
                final b = await pickBytes(['xlsx']);
                if (b == null) return;
                final rep = io.importTeacher(b);
                store.changed();
                if (mounted) await showText(context, 'نتيجة الاستيراد', rep.summary());
              }),
            ),
          ],
        ),
        _card(
          'التلاميذ',
          Icons.people_outline,
          'الأعمدة المقبولة: القسم، رقم النداء، الاسم الكامل، الاسم بالفرنسية، الرقم المدرسي، NNI، تاريخ الميلاد، '
              'مكان الميلاد، الجنس، عنوان الوكيل (يكفي عمودا القسم والاسم). الأقسام غير الموجودة تُنشأ تلقائيا.',
          [
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('تصدير لوائح التلاميذ'),
              onPressed: () => _run(() => saveBytes(context, io.exportStudents(classIds), 'التلاميذ_$y.xlsx', ['xlsx'])),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.upload),
              label: const Text('استيراد التلاميذ'),
              onPressed: () => _run(() async {
                final b = await pickBytes(['xlsx']);
                if (b == null) return;
                final rep = io.importStudents(b, defaultClassId: classIds.length == 1 ? classIds.first : null);
                store.changed();
                if (mounted) await showText(context, 'نتيجة الاستيراد', rep.summary());
                setState(() {});
              }),
            ),
          ],
        ),
        _card(
          'النتائج',
          Icons.leaderboard_outlined,
          'ملف Excel فيه ورقة لكل قسم: معدلات المواد، المجموع، المعدل، الرتبة، التقدير والقرار.',
          [
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('تصدير النتائج'),
              onPressed: classIds.isEmpty
                  ? null
                  : () => _run(() => saveBytes(
                      context, io.exportResults(classIds, term), 'النتائج_${data.info.termName(term)}_$y.xlsx', ['xlsx'])),
            ),
          ],
        ),
        _card(
          'نسخة كاملة بصيغة Excel',
          Icons.inventory_2_outlined,
          'تصدير كل شيء (الإعدادات، المواد، المستويات، الأقسام، التلاميذ، الدرجات) في ملف Excel واحد يمكن فتحه '
              'وتعديله ثم استيراده من جديد. الاستيراد يستبدل بيانات الملف الحالي.',
          [
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('تصدير كل شيء'),
              onPressed: () => _run(() => saveBytes(context, io.exportFull(), 'سيدي_نسخة_كاملة_${y}_${stamp()}.xlsx', ['xlsx'])),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.upload),
              label: const Text('استيراد نسخة كاملة'),
              onPressed: () => _run(() async {
                final b = await pickBytes(['xlsx']);
                if (b == null) return;
                final d = ExcelIO.importFull(b);
                if (!mounted) return;
                if (!await confirm(context, 'استبدال البيانات',
                    'سيتم استبدال كل بيانات الملف الحالي بمحتوى ملف Excel '
                        '(${d.students.length} تلميذ، ${d.classes.length} قسم). متابعة؟',
                    danger: true, ok: 'استبدال')) {
                  return;
                }
                await store.replaceCurrent(d);
                if (mounted) toast(context, 'تم الاستيراد');
              }),
            ),
          ],
        ),
        _card(
          'الترحيل من Access',
          Icons.move_down,
          'صدّر جدول notes من قاعدة Access إلى Excel ثم استورده هنا: يتم إنشاء الأقسام والتلاميذ واستيراد الدرجات '
              'من الأعمدة مثل math_comp1 و ar_dev2 والملاحظات r_fr.',
          [
            SizedBox(
              width: double.infinity,
              child: Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('الامتحانات comp1/comp2/comp3:'),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('كل امتحان لفصله (الثانوي)')),
                    ButtonSegment(value: false, label: Text('كلها للفصل المحدد (الابتدائي)')),
                  ],
                  selected: {accCompByIndex},
                  onSelectionChanged: (s) => setState(() => accCompByIndex = s.first),
                ),
                const Text('الاختبارات dev1/dev2/dev3:'),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('اختبارات الفصل المحدد')),
                    ButtonSegment(value: true, label: Text('كل اختبار لفصله')),
                  ],
                  selected: {accDevByIndex},
                  onSelectionChanged: (s) => setState(() => accDevByIndex = s.first),
                ),
                const Text('الفصل المحدد:'),
                TermSelector(value: accTerm, onChanged: (t) => setState(() => accTerm = t)),
              ]),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.upload),
              label: const Text('استيراد جدول notes'),
              onPressed: () => _run(() async {
                final b = await pickBytes(['xlsx']);
                if (b == null) return;
                final rep = io.importStudents(b,
                    access: AccessGradeOptions(
                        compByIndex: accCompByIndex, devByIndex: accDevByIndex, targetTerm: accTerm));
                store.changed();
                if (mounted) await showText(context, 'نتيجة الاستيراد', rep.summary());
                setState(() {});
              }),
            ),
          ],
        ),
      ]),
      if (busy) const Positioned.fill(child: ColoredBox(color: Colors.black12, child: Center(child: CircularProgressIndicator()))),
    ]);
  }
}
