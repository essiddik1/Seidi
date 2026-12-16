import 'package:flutter/material.dart';

import '../engine.dart';
import '../models.dart';
import '../pdf_reports.dart';
import 'common.dart';
import 'reports_screen.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  String? classId;
  late int term;
  bool byRank = false;

  @override
  void initState() {
    super.initState();
    term = store.term;
    classId = data.sortedClasses.firstOrNull?.id;
  }

  @override
  Widget build(BuildContext context) {
    final k = data.klass(classId ?? '');
    final lv = k == null ? null : data.level(k.levelId);
    final toolbar = Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      ClassDropdown(value: classId, onChanged: (v) => setState(() => classId = v)),
      TermSelector(value: term, onChanged: (t) => setState(() => term = t)),
      FilterChip(label: const Text('ترتيب حسب الرتبة'), selected: byRank, onSelected: (v) => setState(() => byRank = v)),
      if (k != null)
        FilledButton.tonalIcon(
          icon: const Icon(Icons.print),
          label: const Text('كشوف هذا القسم'),
          onPressed: () => openReport(context, ReportKind.bulletins, ReportOptions(classIds: [k.id], term: term)),
        ),
    ]);
    if (k == null || lv == null) {
      return Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: toolbar),
        const Expanded(child: EmptyHint(Icons.class_outlined, 'اختر قسما')),
      ]);
    }
    var rs = store.engine.classResults(k.id, term);
    if (byRank) {
      rs.sort((a, b) => (a.rank ?? 9999).compareTo(b.rank ?? 9999));
    }
    final subs = lv.subjects.where((s) => data.subject(s.subjectId) != null).toList();
    final pts = lv.scheme == Scheme.points;
    final isFinal = term >= data.info.termCount;
    final evaluated = rs.where((r) => r.average != null).toList();
    final passed = evaluated.where((r) => r.status == Status.pass || r.status == Status.cond).length;

    Color? statusColor(StudentResult r) => switch (r.status) {
          Status.pass => Colors.green.shade700,
          Status.cond => Colors.orange.shade800,
          Status.fail => Colors.red.shade700,
          Status.none => null,
        };

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.all(8), child: toolbar),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'الممتحنون: ${evaluated.length} / ${rs.length}   •   الناجحون: $passed   •   نسبة النجاح: '
          '${evaluated.isEmpty ? '-' : '${fmt(100 * passed / evaluated.length, 1)}%'}'
          '${pts ? '' : '   •   مجموع الضوارب: ${fmtMark(subs.fold<double>(0, (a, b) => a + b.coef))}'}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 52,
              dataRowMinHeight: 36,
              dataRowMaxHeight: 40,
              columnSpacing: 14,
              columns: [
                const DataColumn(label: Text('الرتبة')),
                const DataColumn(label: Text('الرقم')),
                const DataColumn(label: Text('الاسم')),
                for (final ls in subs)
                  DataColumn(
                    numeric: true,
                    label: Text(
                      '${data.subject(ls.subjectId)!.nameAr}\n${pts ? '/${fmtMark(ls.maxMark)}' : '×${fmtMark(ls.coef)}'}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                const DataColumn(label: Text('المجموع'), numeric: true),
                DataColumn(label: Text(isFinal && lv.mode == CalcMode.independent ? 'معدل الفصل' : 'المعدل'), numeric: true),
                if (isFinal && lv.mode == CalcMode.independent) const DataColumn(label: Text('السنوي'), numeric: true),
                const DataColumn(label: Text('التقدير')),
                const DataColumn(label: Text('القرار')),
                const DataColumn(label: Text('')),
              ],
              rows: [
                for (final r in rs)
                  DataRow(cells: [
                    DataCell(Text(r.rank?.toString() ?? '')),
                    DataCell(Text('${r.student.number}')),
                    DataCell(Text(r.student.name)),
                    for (final ls in subs)
                      () {
                        final s = r.bySubjectId(ls.subjectId);
                        return DataCell(Text(
                          pts ? fmtMark(s?.avg) : fmt(s?.avg20),
                          style: TextStyle(color: (s?.avg20 ?? 20) < 10 ? Colors.red : null),
                        ));
                      }(),
                    DataCell(Text(pts ? fmtMark(r.total) : fmt(r.total))),
                    DataCell(Text(fmt(r.termAverage), style: const TextStyle(fontWeight: FontWeight.bold))),
                    if (isFinal && lv.mode == CalcMode.independent)
                      DataCell(Text(fmt(r.annual), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(r.mention)),
                    DataCell(Text(r.decision, style: TextStyle(color: statusColor(r), fontWeight: FontWeight.bold))),
                    DataCell(IconButton(
                      tooltip: 'كشف الدرجات',
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                      onPressed: () => openReport(context, ReportKind.bulletins,
                          ReportOptions(classIds: [k.id], term: term, studentIds: [r.student.id])),
                    )),
                  ]),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}
