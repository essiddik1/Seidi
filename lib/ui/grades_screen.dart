import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../models.dart';
import 'common.dart';

class GradesScreen extends StatefulWidget {
  const GradesScreen({super.key});
  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  String? classId;
  String? subjectId;
  late int term;
  bool allSubjects = false; // وضع: امتحانات كل المواد
  final Map<String, FocusNode> _focus = {};

  @override
  void initState() {
    super.initState();
    term = store.term;
    classId = data.sortedClasses.firstOrNull?.id;
    _fixSubject();
  }

  @override
  void dispose() {
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  FocusNode _node(int r, int c) => _focus.putIfAbsent('$r:$c', () => FocusNode());

  void _move(int r, int c, int rows) {
    if (r + 1 < rows) _node(r + 1, c).requestFocus();
  }

  void _fixSubject() {
    final k = data.klass(classId ?? '');
    final lv = k == null ? null : data.level(k.levelId);
    if (lv == null) {
      subjectId = null;
      return;
    }
    if (!lv.subjects.any((s) => s.subjectId == subjectId)) {
      subjectId = lv.subjects.where((s) => data.subject(s.subjectId) != null).firstOrNull?.subjectId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = data.klass(classId ?? '');
    final lv = k == null ? null : data.level(k.levelId);
    final subs = lv?.subjects.where((s) => data.subject(s.subjectId) != null).toList() ?? [];
    final toolbar = Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      ClassDropdown(
          value: classId,
          onChanged: (v) => setState(() {
                classId = v;
                _fixSubject();
              })),
      TermSelector(value: term, onChanged: (t) => setState(() => term = t)),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('مادة واحدة'), icon: Icon(Icons.subject)),
          ButtonSegment(value: true, label: Text('امتحانات كل المواد'), icon: Icon(Icons.grid_on)),
        ],
        selected: {allSubjects},
        onSelectionChanged: (s) => setState(() => allSubjects = s.first),
      ),
      if (!allSubjects && lv != null)
        SizedBox(
          width: 230,
          child: DropdownButtonFormField<String>(
            value: subjectId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المادة', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final ls in subs)
                DropdownMenuItem(
                    value: ls.subjectId,
                    child: Text('${data.subject(ls.subjectId)!.nameAr}  (/${fmtMark(ls.maxMark)})')),
            ],
            onChanged: (v) => setState(() => subjectId = v),
          ),
        ),
    ]);

    Widget body;
    if (k == null || lv == null) {
      body = const EmptyHint(Icons.class_outlined, 'اختر قسما (أو أنشئ الأقسام أولا)');
    } else if (data.studentsOf(k.id).isEmpty) {
      body = const EmptyHint(Icons.people_outline, 'لا يوجد تلاميذ في هذا القسم');
    } else if (allSubjects) {
      body = _allSubjectsGrid(k, lv, subs);
    } else if (subjectId == null) {
      body = const EmptyHint(Icons.menu_book_outlined, 'لا توجد مواد في هذا المستوى');
    } else {
      body = _subjectGrid(k, lv, lv.subjects.firstWhere((s) => s.subjectId == subjectId));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.all(8), child: toolbar),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text('اضغط Enter للانتقال إلى التلميذ التالي. الخانة الفارغة = لم تُرصد الدرجة. الحفظ تلقائي.',
            style: TextStyle(color: Colors.grey, fontSize: 12)),
      ),
      const Divider(),
      Expanded(child: body),
    ]);
  }

  Widget _head(String s, double w) => SizedBox(
        width: w,
        child: Text(s, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      );

  Widget _subjectGrid(SchoolClass k, Level lv, LevelSubject ls) {
    final sts = data.studentsOf(k.id);
    final nDev = lv.devoirsPerTerm;
    final cols = nDev + 2; // اختبارات + امتحان + ملاحظة
    final e = store.engine;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 60 + 260 + nDev * 90 + 90 + 220 + 100 + 40,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              _head('الرقم', 60),
              _head('الاسم', 260),
              for (var i = 0; i < nDev; i++) _head('اختبار ${i + 1}', 90),
              _head('الامتحان', 90),
              _head('الملاحظة', 220),
              _head(lv.scheme == Scheme.points ? 'الدرجة' : 'المعدل', 100),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: sts.length,
              itemBuilder: (c, r) {
                final st = sts[r];
                final g = data.grade(st.id, ls.subjectId, term);
                final res = e.subjectResult(st, lv, ls, term);
                return Container(
                  color: r.isEven ? Theme.of(context).colorScheme.surfaceContainerLowest : null,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Row(children: [
                    SizedBox(width: 60, child: Text('${st.number}', textAlign: TextAlign.center)),
                    SizedBox(width: 260, child: Text(st.name, overflow: TextOverflow.ellipsis)),
                    for (var i = 0; i < nDev; i++)
                      _MarkCell(
                        key: ValueKey('${st.id}|${ls.subjectId}|$term|d$i'),
                        value: g?.dev(i),
                        max: ls.maxMark,
                        focus: _node(r, i),
                        onSubmit: () => _move(r, i, sts.length),
                        onChanged: (v) {
                          data.gradeOrCreate(st.id, ls.subjectId, term).setDev(i, v);
                          store.changed();
                          setState(() {});
                        },
                      ),
                    _MarkCell(
                      key: ValueKey('${st.id}|${ls.subjectId}|$term|c'),
                      value: g?.comp,
                      max: ls.maxMark,
                      focus: _node(r, nDev),
                      onSubmit: () => _move(r, nDev, sts.length),
                      onChanged: (v) {
                        data.gradeOrCreate(st.id, ls.subjectId, term).comp = v;
                        store.changed();
                        setState(() {});
                      },
                    ),
                    SizedBox(
                      width: 220,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: TextFormField(
                          key: ValueKey('${st.id}|${ls.subjectId}|$term|r'),
                          initialValue: g?.remark ?? '',
                          focusNode: _node(r, cols - 1),
                          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                          onFieldSubmitted: (_) => _move(r, cols - 1, sts.length),
                          onChanged: (v) {
                            data.gradeOrCreate(st.id, ls.subjectId, term).remark = v.trim();
                            store.changed();
                          },
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: Text(
                        lv.scheme == Scheme.points ? fmtMark(res.avg) : fmt(res.avg20),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: (res.avg20 ?? 20) < 10 ? Colors.red : null,
                        ),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _allSubjectsGrid(SchoolClass k, Level lv, List<LevelSubject> subs) {
    final sts = data.studentsOf(k.id);
    final e = store.engine;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 50 + 230 + subs.length * 84 + 90 + 40,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              _head('الرقم', 50),
              _head('الاسم', 230),
              for (final ls in subs) _head('${data.subject(ls.subjectId)!.nameAr}\n/${fmtMark(ls.maxMark)}', 84),
              _head('المعدل', 90),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: sts.length,
              itemBuilder: (c, r) {
                final st = sts[r];
                final res = e.studentResult(st, term);
                return Container(
                  color: r.isEven ? Theme.of(context).colorScheme.surfaceContainerLowest : null,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Row(children: [
                    SizedBox(width: 50, child: Text('${st.number}', textAlign: TextAlign.center)),
                    SizedBox(width: 230, child: Text(st.name, overflow: TextOverflow.ellipsis)),
                    for (var j = 0; j < subs.length; j++)
                      _MarkCell(
                        key: ValueKey('${st.id}|${subs[j].subjectId}|$term|c'),
                        width: 84,
                        value: data.grade(st.id, subs[j].subjectId, term)?.comp,
                        max: subs[j].maxMark,
                        focus: _node(r, j),
                        onSubmit: () => _move(r, j, sts.length),
                        onChanged: (v) {
                          data.gradeOrCreate(st.id, subs[j].subjectId, term).comp = v;
                          store.changed();
                          setState(() {});
                        },
                      ),
                    SizedBox(
                      width: 90,
                      child: Text(fmt(res.termAverage),
                          textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _MarkCell extends StatefulWidget {
  final double? value;
  final double max;
  final FocusNode focus;
  final VoidCallback onSubmit;
  final ValueChanged<double?> onChanged;
  final double width;
  const _MarkCell({
    super.key,
    required this.value,
    required this.max,
    required this.focus,
    required this.onSubmit,
    required this.onChanged,
    this.width = 90,
  });
  @override
  State<_MarkCell> createState() => _MarkCellState();
}

class _MarkCellState extends State<_MarkCell> {
  late final TextEditingController c = TextEditingController(text: fmtMark(widget.value));
  bool bad = false;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: TextField(
          controller: c,
          focusNode: widget.focus,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,٠-٩٫]'))],
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            enabledBorder: bad ? const OutlineInputBorder(borderSide: BorderSide(color: Colors.red, width: 2)) : null,
            focusedBorder: bad ? const OutlineInputBorder(borderSide: BorderSide(color: Colors.red, width: 2)) : null,
          ),
          onSubmitted: (_) => widget.onSubmit(),
          onChanged: (s) {
            final v = parseMark(s);
            final invalid = s.trim().isNotEmpty && (v == null || v < 0 || v > widget.max);
            setState(() => bad = invalid);
            if (!invalid) widget.onChanged(v);
          },
        ),
      ),
    );
  }
}
