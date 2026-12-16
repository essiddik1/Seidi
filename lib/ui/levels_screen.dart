import 'package:flutter/material.dart';

import '../engine.dart';
import '../models.dart';
import 'common.dart';

class LevelsScreen extends StatefulWidget {
  const LevelsScreen({super.key});
  @override
  State<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends State<LevelsScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(children: [
        const TabBar(isScrollable: true, tabs: [
          Tab(text: 'المستويات والضوارب'),
          Tab(text: 'المواد'),
          Tab(text: 'سلالم التقديرات'),
          Tab(text: 'التوجيه'),
        ]),
        Expanded(
          child: TabBarView(children: [
            _levelsTab(),
            _subjectsTab(),
            _mentionsTab(),
            _orientationTab(),
          ]),
        ),
      ]),
    );
  }

  // ------------------------------------------------------- المستويات
  Widget _levelsTab() {
    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(spacing: 8, children: [
        FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('مستوى جديد'),
          onPressed: () async {
            final n = await askText(context, 'اسم المستوى', hint: 'مثال: 1AS أو 5AF');
            if (n == null || n.trim().isEmpty) return;
            final lv = Level(name: n.trim(), mentionScaleId: data.mentionScales.firstOrNull?.id ?? '');
            data.levels.add(lv);
            store.changed();
            if (mounted) await _editLevel(lv);
          },
        ),
      ]),
      const SizedBox(height: 8),
      const Text(
          'لكل مستوى: نظام الحساب، المواد، الضوارب أو الدرجات القصوى، معدل النجاح والتقديرات. '
          'الأقسام (مثل 1AS1 و1AS2) تتبع مستواها.',
          style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 8),
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: true,
        onReorder: (a, b) {
          if (b > a) b--;
          final x = data.levels.removeAt(a);
          data.levels.insert(b, x);
          store.changed();
          setState(() {});
        },
        children: [
          for (final lv in data.levels)
            Card(
              key: ValueKey(lv.id),
              child: ListTile(
                leading: CircleAvatar(child: Text(lv.name.length > 3 ? lv.name.substring(0, 3) : lv.name)),
                title: Text('${lv.name}  —  ${lv.cycleLabel}'),
                subtitle: Text(
                  '${lv.scheme == Scheme.coef ? 'بالضوارب' : 'بمجموع الدرجات'} • '
                  '${lv.mode == CalcMode.cumulative ? 'تراكمي' : 'فصول مستقلة'} • '
                  '${lv.subjects.length} مادة • النجاح: ${fmtMark(lv.passMark)} • '
                  'الأقسام: ${data.classes.where((c) => c.levelId == lv.id).map((c) => c.name).join('، ')}',
                ),
                onTap: () => _editLevel(lv),
                trailing: const Icon(Icons.edit),
              ),
            ),
        ],
      ),
    ]);
  }

  Future<void> _editLevel(Level lv) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LevelEditor(level: lv)));
    setState(() {});
  }

  // ------------------------------------------------------- المواد
  Widget _subjectsTab() {
    return ListView(padding: const EdgeInsets.all(12), children: [
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('مادة جديدة'),
        onPressed: () => _editSubject(null),
      ),
      const SizedBox(height: 8),
      const Text('الرمز يستعمل في الاستيراد من Access (مثل math_comp1) وفي أسماء أوراق Excel.',
          style: TextStyle(color: Colors.grey)),
      for (final s in data.subjects)
        Card(
          child: ListTile(
            title: Text('${s.nameAr}  —  ${s.nameFr}'),
            subtitle: Text('الرمز: ${s.code}  •  المستويات: '
                '${data.levels.where((l) => l.subjects.any((x) => x.subjectId == s.id)).map((l) => l.name).join('، ')}'),
            onTap: () => _editSubject(s),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(context, 'حذف المادة', 'حذف "${s.nameAr}" من كل المستويات؟ ستحذف درجاتها أيضا.',
                    danger: true, ok: 'حذف')) {
                  return;
                }
                data.subjects.remove(s);
                for (final l in data.levels) {
                  l.subjects.removeWhere((x) => x.subjectId == s.id);
                }
                for (final m in data.grades.values) {
                  m.remove(s.id);
                }
                store.changed();
                setState(() {});
              },
            ),
          ),
        ),
    ]);
  }

  Future<void> _editSubject(Subject? s) async {
    final ar = TextEditingController(text: s?.nameAr ?? '');
    final fr = TextEditingController(text: s?.nameFr ?? '');
    final code = TextEditingController(text: s?.code ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s == null ? 'مادة جديدة' : 'تعديل المادة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ar, decoration: const InputDecoration(labelText: 'الاسم بالعربية')),
          TextField(controller: fr, decoration: const InputDecoration(labelText: 'الاسم بالفرنسية')),
          TextField(controller: code, decoration: const InputDecoration(labelText: 'الرمز (بالحروف اللاتينية)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true || ar.text.trim().isEmpty) return;
    if (s == null) {
      data.subjects.add(Subject(code: code.text.trim(), nameAr: ar.text.trim(), nameFr: fr.text.trim()));
    } else {
      s.nameAr = ar.text.trim();
      s.nameFr = fr.text.trim();
      s.code = code.text.trim();
    }
    store.changed();
    setState(() {});
  }

  // ------------------------------------------------------- التقديرات
  Widget _mentionsTab() {
    return ListView(padding: const EdgeInsets.all(12), children: [
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('سلم جديد'),
        onPressed: () {
          data.mentionScales.add(MentionScale(name: 'سلم جديد', rules: [MentionRule(10, 'مقبول')]));
          store.changed();
          setState(() {});
        },
      ),
      const SizedBox(height: 8),
      const Text('يأخذ التلميذ أعلى تقدير يكون معدله (على 20) أكبر من أو يساوي حده الأدنى.',
          style: TextStyle(color: Colors.grey)),
      for (final m in data.mentionScales)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: m.name,
                    decoration: const InputDecoration(labelText: 'اسم السلم'),
                    onChanged: (v) {
                      m.name = v;
                      store.changed();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    data.mentionScales.remove(m);
                    store.changed();
                    setState(() {});
                  },
                ),
              ]),
              for (final r in m.rules)
                Row(key: ObjectKey(r), children: [
                  SizedBox(
                    width: 110,
                    child: TextFormField(
                      initialValue: fmtMark(r.min),
                      decoration: const InputDecoration(labelText: 'من (≥)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        r.min = parseMark(v) ?? 0;
                        store.changed();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      initialValue: r.label,
                      decoration: const InputDecoration(labelText: 'التقدير'),
                      onChanged: (v) {
                        r.label = v;
                        store.changed();
                      },
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () {
                      m.rules.remove(r);
                      store.changed();
                      setState(() {});
                    },
                  ),
                ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة تقدير'),
                  onPressed: () {
                    m.rules.add(MentionRule(0, ''));
                    store.changed();
                    setState(() {});
                  },
                ),
              ),
            ]),
          ),
        ),
    ]);
  }

  // ------------------------------------------------------- التوجيه
  Widget _orientationTab() {
    return ListView(padding: const EdgeInsets.all(12), children: [
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('شعبة توجيه جديدة'),
        onPressed: () {
          data.orientations.add(OrientationProfile(name: 'شعبة جديدة'));
          store.changed();
          setState(() {});
        },
      ),
      const SizedBox(height: 8),
      const Text('معدل التوجيه = مجموع (معدل المادة × ضاربها في الشعبة) ÷ مجموع الضوارب. يظهر في تقرير "التوجيه".',
          style: TextStyle(color: Colors.grey)),
      for (final o in data.orientations)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    initialValue: o.name,
                    decoration: const InputDecoration(labelText: 'اسم الشعبة'),
                    onChanged: (v) {
                      o.name = v;
                      store.changed();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: o.levelName,
                    decoration: const InputDecoration(labelText: 'المستوى (مثل 4AS)'),
                    onChanged: (v) {
                      o.levelName = v.trim();
                      store.changed();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    data.orientations.remove(o);
                    store.changed();
                    setState(() {});
                  },
                ),
              ]),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final s in data.subjects.where((s) => s.code.isNotEmpty))
                  SizedBox(
                    width: 120,
                    child: TextFormField(
                      initialValue: o.weights[s.code] == null ? '' : fmtMark(o.weights[s.code]),
                      decoration: InputDecoration(labelText: s.nameAr),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        final x = parseMark(v);
                        if (x == null || x == 0) {
                          o.weights.remove(s.code);
                        } else {
                          o.weights[s.code] = x;
                        }
                        store.changed();
                      },
                    ),
                  ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

// =========================================================== محرر المستوى

class LevelEditor extends StatefulWidget {
  final Level level;
  const LevelEditor({super.key, required this.level});
  @override
  State<LevelEditor> createState() => _LevelEditorState();
}

class _LevelEditorState extends State<LevelEditor> {
  Level get lv => widget.level;

  void ch(VoidCallback f) {
    setState(f);
    store.changed();
  }

  Widget num(String label, double? v, ValueChanged<double?> on, {double w = 120, bool nullable = false}) => SizedBox(
        width: w,
        child: TextFormField(
          initialValue: v == null ? '' : fmtMark(v),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (s) {
            final x = parseMark(s);
            if (x == null && !nullable) return;
            on(x);
            store.changed();
          },
        ),
      );

  Widget txt(String label, String v, ValueChanged<String> on, {double w = 200}) => SizedBox(
        width: w,
        child: TextFormField(
          initialValue: v,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          onChanged: (s) {
            on(s);
            store.changed();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final terms = data.info.termCount;
    while (lv.compWeights.length < terms) {
      lv.compWeights.add(lv.compWeights.length + 1.0);
    }
    while (lv.termWeights.length < terms) {
      lv.termWeights.add(1);
    }
    final pts = lv.scheme == Scheme.points;
    return Scaffold(
      appBar: AppBar(title: Text('المستوى: ${lv.name}'), actions: [
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'copy') {
              final src = await showDialog<Level>(
                context: context,
                builder: (c) => SimpleDialog(title: const Text('نسخ المواد والإعدادات من مستوى'), children: [
                  for (final l in data.levels.where((l) => l.id != lv.id))
                    SimpleDialogOption(onPressed: () => Navigator.pop(c, l), child: Text(l.name)),
                ]),
              );
              if (src == null) return;
              final j = src.toJson()
                ..['id'] = lv.id
                ..['name'] = lv.name;
              final copy = Level.fromJson(j);
              final i = data.levels.indexOf(lv);
              data.levels[i] = copy;
              store.changed();
              if (context.mounted) {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => LevelEditor(level: copy)));
              }
            }
            if (v == 'del') {
              final used = data.classes.where((c) => c.levelId == lv.id).length;
              if (used > 0) {
                if (context.mounted) toast(context, 'لا يمكن حذف مستوى به $used أقسام. احذف الأقسام أو انقلها أولا.', error: true);
                return;
              }
              if (!context.mounted) return;
              if (await confirm(context, 'حذف المستوى', 'حذف المستوى ${lv.name}؟', danger: true, ok: 'حذف')) {
                data.levels.remove(lv);
                store.changed();
                if (context.mounted) Navigator.pop(context);
              }
            }
          },
          itemBuilder: (c) => const [
            PopupMenuItem(value: 'copy', child: Text('نسخ من مستوى آخر')),
            PopupMenuItem(value: 'del', child: Text('حذف المستوى')),
          ],
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 12, runSpacing: 12, children: [
          txt('اسم المستوى', lv.name, (v) => lv.name = v.trim(), w: 140),
          txt('المرحلة (تظهر في الكشف)', lv.cycleLabel, (v) => lv.cycleLabel = v, w: 200),
        ]),
        const SectionTitle('نظام الحساب'),
        SegmentedButton<Scheme>(
          segments: const [
            ButtonSegment(value: Scheme.coef, label: Text('بالضوارب (الإعدادي/الثانوي)')),
            ButtonSegment(value: Scheme.points, label: Text('بمجموع الدرجات (الابتدائي)')),
          ],
          selected: {lv.scheme},
          onSelectionChanged: (s) => ch(() {
            lv.scheme = s.first;
            if (lv.scheme == Scheme.points) {
              for (final x in lv.subjects) {
                x.coef = x.maxMark;
              }
            }
          }),
        ),
        const SizedBox(height: 12),
        SegmentedButton<CalcMode>(
          segments: const [
            ButtonSegment(value: CalcMode.cumulative, label: Text('تراكمي عبر الفصول')),
            ButtonSegment(value: CalcMode.independent, label: Text('كل فصل مستقل')),
          ],
          selected: {lv.mode},
          onSelectionChanged: (s) => ch(() => lv.mode = s.first),
        ),
        const SizedBox(height: 8),
        Text(
          lv.mode == CalcMode.cumulative
              ? 'معدل المادة في الفصل ف = (مجموع الامتحانات حتى الفصل ف × أوزانها + معدل كل الاختبارات × وزنها) ÷ مجموع الأوزان. '
                  'معدل الفصل الأخير هو المعدل السنوي.'
              : 'معدل المادة في كل فصل = (معدل اختبارات الفصل × وزنها + الامتحان × وزنه) ÷ مجموع الوزنين. '
                  'المعدل السنوي = متوسط معدلات الفصول بالأوزان المحددة.',
          style: const TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<int>(
              value: lv.devoirsPerTerm.clamp(0, 6),
              decoration: const InputDecoration(labelText: 'عدد الاختبارات في الفصل', border: OutlineInputBorder()),
              items: [for (var i = 0; i <= 6; i++) DropdownMenuItem(value: i, child: Text('$i'))],
              onChanged: (v) => ch(() => lv.devoirsPerTerm = v ?? 0),
            ),
          ),
          if (lv.devoirsPerTerm > 0) num('وزن معدل الاختبارات', lv.devWeight, (v) => lv.devWeight = v!, w: 150),
          if (lv.mode == CalcMode.cumulative)
            for (var t = 1; t <= terms; t++)
              num('وزن امتحان ${data.info.termName(t)}', lv.compWeights[t - 1], (v) => lv.compWeights[t - 1] = v!, w: 150)
          else ...[
            num('وزن الامتحان', lv.compWeightIndep, (v) => lv.compWeightIndep = v!, w: 130),
            for (var t = 1; t <= terms; t++)
              num('وزن ${data.info.termName(t)} في السنوي', lv.termWeights[t - 1], (v) => lv.termWeights[t - 1] = v!, w: 170),
          ],
        ]),
        const SectionTitle('القرار والتقدير والرتبة'),
        Wrap(spacing: 12, runSpacing: 12, children: [
          num('معدل النجاح', lv.passMark, (v) => lv.passMark = v!),
          num('النجاح المشروط (اختياري)', lv.condMark, (v) => lv.condMark = v, w: 180, nullable: true),
          txt('عبارة النجاح', lv.passLabel, (v) => lv.passLabel = v, w: 160),
          txt('عبارة النجاح المشروط', lv.condLabel, (v) => lv.condLabel = v, w: 180),
          txt('عبارة الرسوب', lv.failLabel, (v) => lv.failLabel = v, w: 160),
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<String>(
              value: data.mentionScales.any((m) => m.id == lv.mentionScaleId) ? lv.mentionScaleId : null,
              decoration: const InputDecoration(labelText: 'سلم التقديرات', border: OutlineInputBorder()),
              items: [for (final m in data.mentionScales) DropdownMenuItem(value: m.id, child: Text(m.name))],
              onChanged: (v) => ch(() => lv.mentionScaleId = v ?? ''),
            ),
          ),
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<RankMode>(
              value: lv.rankMode,
              decoration: const InputDecoration(labelText: 'إظهار الرتبة في الكشف', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: RankMode.always, child: Text('دائما')),
                DropdownMenuItem(value: RankMode.minAverage, child: Text('إذا كان المعدل ≥ حد معين')),
                DropdownMenuItem(value: RankMode.topN, child: Text('للأوائل فقط')),
                DropdownMenuItem(value: RankMode.never, child: Text('أبدا')),
              ],
              onChanged: (v) => ch(() => lv.rankMode = v ?? RankMode.always),
            ),
          ),
          if (lv.rankMode == RankMode.minAverage || lv.rankMode == RankMode.topN)
            num(lv.rankMode == RankMode.topN ? 'عدد الأوائل' : 'الحد الأدنى للمعدل', lv.rankValue, (v) => lv.rankValue = v!),
        ]),
        const SectionTitle('المواد'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              for (var i = 0; i < lv.subjects.length; i++) _subjectRow(lv.subjects[i], i, pts),
              const Divider(),
              Row(children: [
                const Spacer(),
                Text(pts
                    ? 'مجموع الدرجات القصوى: ${fmtMark(lv.subjects.fold<double>(0, (a, b) => a + b.maxMark))}'
                    : 'مجموع الضوارب: ${fmtMark(lv.subjects.fold<double>(0, (a, b) => a + b.coef))}'),
              ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة مادة'),
                  onPressed: () async {
                    final avail = data.subjects.where((s) => !lv.subjects.any((x) => x.subjectId == s.id)).toList();
                    final s = await showDialog<Subject>(
                      context: context,
                      builder: (c) => SimpleDialog(title: const Text('اختر المادة'), children: [
                        for (final s in avail)
                          SimpleDialogOption(onPressed: () => Navigator.pop(c, s), child: Text(s.nameAr)),
                        if (avail.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('كل المواد مضافة. أنشئ مادة جديدة من تبويب "المواد".'),
                          ),
                      ]),
                    );
                    if (s == null) return;
                    ch(() => lv.subjects.add(LevelSubject(subjectId: s.id, coef: pts ? 20 : 1, maxMark: 20)));
                  },
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 40),
      ]),
    );
  }

  Widget _subjectRow(LevelSubject ls, int i, bool pts) {
    final s = data.subject(ls.subjectId);
    return Padding(
      key: ObjectKey(ls),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 3, child: Text(s?.nameAr ?? '?', style: const TextStyle(fontWeight: FontWeight.bold))),
        if (!pts) ...[
          num('الضارب', ls.coef, (v) => ls.coef = v!, w: 90),
          const SizedBox(width: 8),
        ],
        num('الدرجة القصوى', ls.maxMark, (v) {
          ls.maxMark = v!;
          if (pts) ls.coef = v;
        }, w: 110),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: TextFormField(
            initialValue: ls.altNameAr ?? '',
            decoration: const InputDecoration(labelText: 'اسم خاص بهذا المستوى (اختياري)', border: OutlineInputBorder()),
            onChanged: (v) {
              ls.altNameAr = v.trim().isEmpty ? null : v.trim();
              store.changed();
            },
          ),
        ),
        IconButton(
          tooltip: 'أعلى',
          icon: const Icon(Icons.arrow_upward),
          onPressed: i == 0 ? null : () => ch(() => lv.subjects.insert(i - 1, lv.subjects.removeAt(i))),
        ),
        IconButton(
          tooltip: 'حذف من المستوى',
          icon: const Icon(Icons.close),
          onPressed: () => ch(() => lv.subjects.removeAt(i)),
        ),
      ]),
    );
  }
}
