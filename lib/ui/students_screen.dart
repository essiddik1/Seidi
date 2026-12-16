import 'package:flutter/material.dart';

import '../models.dart';
import 'common.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String? classId;
  String filter = '';

  @override
  void initState() {
    super.initState();
    classId = data.sortedClasses.firstOrNull?.id;
  }

  Future<void> _editClass(SchoolClass? k) async {
    if (data.levels.isEmpty) {
      toast(context, 'أنشئ مستوى أولا من شاشة "المواد والمستويات"', error: true);
      return;
    }
    final name = TextEditingController(text: k?.name ?? '');
    final teacher = TextEditingController(text: k?.teacher ?? '');
    String levelId = k?.levelId ?? data.levels.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(k == null ? 'قسم جديد' : 'تعديل القسم'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم القسم (مثل 1AS1)'),
              onChanged: (v) {
                final g = data.guessLevel(v);
                if (g != null && k == null) set(() => levelId = g.id);
              },
            ),
            DropdownButtonFormField<String>(
              value: levelId,
              decoration: const InputDecoration(labelText: 'المستوى'),
              items: [for (final l in data.levels) DropdownMenuItem(value: l.id, child: Text('${l.name} — ${l.cycleLabel}'))],
              onChanged: (v) => set(() => levelId = v!),
            ),
            TextField(controller: teacher, decoration: const InputDecoration(labelText: 'المعلم / الأستاذ الرئيسي (اختياري)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    if (k == null) {
      if (data.classByName(name.text) != null) {
        if (mounted) toast(context, 'يوجد قسم بهذا الاسم', error: true);
        return;
      }
      final nk = SchoolClass(name: name.text.trim(), levelId: levelId, teacher: teacher.text.trim());
      data.classes.add(nk);
      classId = nk.id;
    } else {
      k.name = name.text.trim();
      k.levelId = levelId;
      k.teacher = teacher.text.trim();
    }
    store.changed();
    setState(() {});
  }

  Future<void> _deleteClass(SchoolClass k) async {
    final n = data.studentsOf(k.id).length;
    if (!await confirm(context, 'حذف القسم', 'حذف القسم ${k.name} مع تلاميذه ($n) ودرجاتهم نهائيا؟', danger: true, ok: 'حذف')) {
      return;
    }
    for (final s in data.studentsOf(k.id)) {
      data.grades.remove(s.id);
    }
    data.students.removeWhere((s) => s.classId == k.id);
    data.classes.remove(k);
    classId = data.sortedClasses.firstOrNull?.id;
    store.changed();
    setState(() {});
  }

  Future<void> _editStudent(Student? s) async {
    final k = data.klass(classId ?? '');
    if (k == null) return;
    final next = data.studentsOf(k.id).fold<int>(0, (a, b) => b.number > a ? b.number : a) + 1;
    final st = s ?? Student(classId: k.id, number: next, name: '');
    final c = {
      'number': TextEditingController(text: '${st.number}'),
      'name': TextEditingController(text: st.name),
      'nameFr': TextEditingController(text: st.nameFr),
      'matricule': TextEditingController(text: st.matricule),
      'nni': TextEditingController(text: st.nni),
      'birthDate': TextEditingController(text: st.birthDate),
      'birthPlace': TextEditingController(text: st.birthPlace),
      'contact': TextEditingController(text: st.contact),
      'decision': TextEditingController(text: st.decisionOverride),
    };
    var gender = st.gender;
    var targetClass = st.classId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          Widget f(String k, String label, {double w = 250}) => SizedBox(
                width: w,
                child: TextField(controller: c[k], decoration: InputDecoration(labelText: label)),
              );
          return AlertDialog(
            title: Text(s == null ? 'تلميذ جديد' : 'تعديل بيانات التلميذ'),
            content: SingleChildScrollView(
              child: Wrap(spacing: 12, runSpacing: 4, children: [
                f('number', 'رقم النداء', w: 100),
                f('name', 'الاسم الكامل', w: 300),
                f('nameFr', 'الاسم بالفرنسية'),
                f('matricule', 'الرقم المدرسي'),
                f('nni', 'الرقم الوطني NNI'),
                f('birthDate', 'تاريخ الميلاد'),
                f('birthPlace', 'مكان الميلاد'),
                f('contact', 'عنوان الوكيل / الهاتف'),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'الجنس'),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('-')),
                      DropdownMenuItem(value: 'M', child: Text('ذكر')),
                      DropdownMenuItem(value: 'F', child: Text('أنثى')),
                    ],
                    onChanged: (v) => set(() => gender = v ?? ''),
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    value: targetClass,
                    decoration: const InputDecoration(labelText: 'القسم'),
                    items: [for (final k in data.sortedClasses) DropdownMenuItem(value: k.id, child: Text(k.name))],
                    onChanged: (v) => set(() => targetClass = v ?? targetClass),
                  ),
                ),
                f('decision', 'قرار يدوي (اختياري، مثل: مطرود نهائيا)', w: 320),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
            ],
          );
        },
      ),
    );
    if (ok != true || c['name']!.text.trim().isEmpty) return;
    st
      ..number = int.tryParse(c['number']!.text.trim()) ?? st.number
      ..name = c['name']!.text.trim()
      ..nameFr = c['nameFr']!.text.trim()
      ..matricule = c['matricule']!.text.trim()
      ..nni = c['nni']!.text.trim()
      ..birthDate = c['birthDate']!.text.trim()
      ..birthPlace = c['birthPlace']!.text.trim()
      ..contact = c['contact']!.text.trim()
      ..decisionOverride = c['decision']!.text.trim()
      ..gender = gender
      ..classId = targetClass;
    if (s == null) data.students.add(st);
    store.changed();
    setState(() {});
  }

  Future<void> _pasteNames() async {
    final k = data.klass(classId ?? '');
    if (k == null) return;
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إضافة سريعة للتلاميذ — ${k.name}'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: c,
            maxLines: 14,
            decoration: const InputDecoration(
                hintText: 'اكتب أو الصق اسما في كل سطر', border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok != true) return;
    var n = data.studentsOf(k.id).fold<int>(0, (a, b) => b.number > a ? b.number : a);
    var added = 0;
    for (final line in c.text.split('\n')) {
      final name = line.trim();
      if (name.isEmpty) continue;
      data.students.add(Student(classId: k.id, number: ++n, name: name));
      added++;
    }
    store.changed();
    setState(() {});
    if (mounted) toast(context, 'تمت إضافة $added تلميذ');
  }

  Future<void> _renumber() async {
    final k = data.klass(classId ?? '');
    if (k == null) return;
    final byName = await showDialog<bool>(
      context: context,
      builder: (c) => SimpleDialog(title: const Text('إعادة الترقيم'), children: [
        SimpleDialogOption(onPressed: () => Navigator.pop(c, false), child: const Text('حسب الترتيب الحالي (1، 2، 3 ... بدون فراغات)')),
        SimpleDialogOption(onPressed: () => Navigator.pop(c, true), child: const Text('حسب الترتيب الأبجدي للأسماء')),
      ]),
    );
    if (byName == null) return;
    final l = data.studentsOf(k.id);
    if (byName) l.sort((a, b) => a.name.compareTo(b.name));
    for (var i = 0; i < l.length; i++) {
      l[i].number = i + 1;
    }
    store.changed();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 1100;
    final classes = data.sortedClasses;
    if (classId != null && data.klass(classId!) == null) classId = classes.firstOrNull?.id;

    final classPanel = Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: FilledButton.icon(onPressed: () => _editClass(null), icon: const Icon(Icons.add), label: const Text('قسم جديد')),
      ),
      Expanded(
        child: ListView(children: [
          for (final k in classes)
            ListTile(
              selected: k.id == classId,
              title: Text(k.name),
              subtitle: Text('${data.level(k.levelId)?.name ?? ''} • ${data.studentsOf(k.id).length} تلميذ'),
              onTap: () => setState(() => classId = k.id),
              trailing: PopupMenuButton<String>(
                onSelected: (v) => v == 'e' ? _editClass(k) : _deleteClass(k),
                itemBuilder: (c) => const [
                  PopupMenuItem(value: 'e', child: Text('تعديل')),
                  PopupMenuItem(value: 'd', child: Text('حذف')),
                ],
              ),
            ),
        ]),
      ),
    ]);

    final k = data.klass(classId ?? '');
    var sts = k == null ? <Student>[] : data.studentsOf(k.id);
    if (filter.isNotEmpty) sts = sts.where((s) => s.name.contains(filter) || '${s.number}' == filter).toList();

    final toolbar = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (!wide) ...[
        ClassDropdown(value: classId, onChanged: (v) => setState(() => classId = v)),
        IconButton(onPressed: () => _editClass(null), icon: const Icon(Icons.add_box_outlined), tooltip: 'قسم جديد'),
        if (k != null) IconButton(onPressed: () => _editClass(k), icon: const Icon(Icons.edit_outlined), tooltip: 'تعديل القسم'),
      ],
      if (k != null) ...[
        FilledButton.icon(onPressed: () => _editStudent(null), icon: const Icon(Icons.person_add), label: const Text('تلميذ')),
        OutlinedButton.icon(onPressed: _pasteNames, icon: const Icon(Icons.playlist_add), label: const Text('إضافة سريعة')),
        OutlinedButton.icon(onPressed: _renumber, icon: const Icon(Icons.format_list_numbered), label: const Text('إعادة الترقيم')),
        SizedBox(
          width: 200,
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => filter = v.trim()),
          ),
        ),
      ],
    ]);

    final list = k == null
        ? const EmptyHint(Icons.class_outlined, 'أنشئ قسما أولا، أو استورد التلاميذ من Excel (تُنشأ الأقسام تلقائيا).')
        : sts.isEmpty
            ? const EmptyHint(Icons.people_outline, 'لا يوجد تلاميذ في هذا القسم')
            : ListView.builder(
                itemCount: sts.length,
                itemBuilder: (c, i) {
                  final s = sts[i];
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(child: Text('${s.number}')),
                      title: Text(s.name),
                      subtitle: Text([
                        if (s.gender.isNotEmpty) s.gender == 'M' ? 'ذكر' : 'أنثى',
                        if (s.matricule.isNotEmpty) 'رقم: ${s.matricule}',
                        if (s.contact.isNotEmpty) s.contact,
                        if (s.decisionOverride.isNotEmpty) 'قرار: ${s.decisionOverride}',
                      ].join(' • ')),
                      onTap: () => _editStudent(s),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, 'حذف تلميذ', 'حذف ${s.name} ودرجاته؟', danger: true, ok: 'حذف')) {
                            data.students.remove(s);
                            data.grades.remove(s.id);
                            store.changed();
                            setState(() {});
                          }
                        },
                      ),
                    ),
                  );
                },
              );

    final right = Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: toolbar),
      Expanded(child: list),
    ]);

    if (!wide) return right;
    return Row(children: [
      SizedBox(width: 250, child: classPanel),
      const VerticalDivider(width: 1),
      Expanded(child: right),
    ]);
  }
}
