import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../engine.dart';
import '../pdf_reports.dart';
import 'common.dart';

void openReport(BuildContext context, ReportKind kind, ReportOptions o) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => PdfViewPage(kind: kind, options: o)));
}

class PdfViewPage extends StatelessWidget {
  final ReportKind kind;
  final ReportOptions options;
  const PdfViewPage({super.key, required this.kind, required this.options});

  @override
  Widget build(BuildContext context) {
    final name = '${kind.title}_${data.info.termName(options.term)}_${stamp()}.pdf'.replaceAll(' ', '_');
    return Scaffold(
      appBar: AppBar(title: Text(kind.title)),
      body: PdfPreview(
        build: (PdfPageFormat f) => PdfReports(data).build(kind, options),
        pdfFileName: name,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        allowSharing: true,
        allowPrinting: true,
        loadingWidget: const Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('جاري إعداد الوثيقة...'),
        ]),
        actions: [
          PdfPreviewAction(
            icon: const Icon(Icons.save_alt),
            onPressed: (context, build, format) async {
              final bytes = await build(format);
              if (context.mounted) await saveBytes(context, bytes, name, ['pdf']);
            },
          ),
        ],
      ),
    );
  }
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportKind kind = ReportKind.bulletins;
  List<String> classIds = [];
  late int term;
  String gender = '';
  int topN = 5;
  double threshold = 10;
  bool landscape = false;
  Set<String> subjectIds = {};

  @override
  void initState() {
    super.initState();
    term = store.term;
    final first = data.sortedClasses.firstOrNull;
    if (first != null) classIds = [first.id];
  }

  bool get _needsSubjects => kind == ReportKind.subjectSheet || kind == ReportKind.blankSheet;
  bool get _hasGender => const {
        ReportKind.classList,
        ReportKind.ranking,
        ReportKind.resultsNoDecision,
        ReportKind.topN,
        ReportKind.failing,
        ReportKind.below,
        ReportKind.detailed,
        ReportKind.analysis,
      }.contains(kind);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 1000;
    final kinds = ListView(children: [
      for (final k in ReportKind.values)
        ListTile(
          selected: k == kind,
          leading: Icon(_icon(k)),
          title: Text(k.title),
          subtitle: Text(k.desc, maxLines: 2),
          onTap: () => setState(() => kind = k),
        ),
    ]);
    final allSubjects = <String, String>{};
    for (final cid in classIds) {
      final lv = data.level(data.klass(cid)?.levelId ?? '');
      for (final ls in lv?.subjects ?? []) {
        final s = data.subject(ls.subjectId);
        if (s != null) allSubjects[s.id] = s.nameAr;
      }
    }
    final names = classIds.map((id) => data.klass(id)?.name).whereType<String>().join('، ');
    final opts = ListView(padding: const EdgeInsets.all(16), children: [
      Text(kind.title, style: Theme.of(context).textTheme.titleLarge),
      Text(kind.desc, style: const TextStyle(color: Colors.grey)),
      const SectionTitle('الأقسام'),
      Row(children: [
        Expanded(child: Text(names.isEmpty ? 'لم يتم اختيار أي قسم' : names)),
        OutlinedButton.icon(
          icon: const Icon(Icons.checklist),
          label: const Text('اختيار'),
          onPressed: () async {
            final r = await pickClasses(context, classIds);
            if (r != null) setState(() => classIds = r);
          },
        ),
      ]),
      if (kind != ReportKind.classList) ...[
        const SectionTitle('الفصل'),
        Align(alignment: Alignment.centerRight, child: TermSelector(value: term, onChanged: (t) => setState(() => term = t))),
      ],
      if (_hasGender) ...[
        const SectionTitle('التلاميذ'),
        Align(
          alignment: Alignment.centerRight,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: '', label: Text('الكل')),
              ButtonSegment(value: 'M', label: Text('الذكور')),
              ButtonSegment(value: 'F', label: Text('الإناث')),
            ],
            selected: {gender},
            onSelectionChanged: (s) => setState(() => gender = s.first),
          ),
        ),
      ],
      if (kind == ReportKind.topN) ...[
        const SectionTitle('عدد الأوائل'),
        Slider(
          value: topN.toDouble(),
          min: 1,
          max: 20,
          divisions: 19,
          label: '$topN',
          onChanged: (v) => setState(() => topN = v.round()),
        ),
      ],
      if (kind == ReportKind.below) ...[
        const SectionTitle('الحد (المعدل أقل من)'),
        SizedBox(
          width: 140,
          child: TextFormField(
            initialValue: fmtMark(threshold),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (v) => threshold = parseMark(v) ?? threshold,
          ),
        ),
      ],
      if (_needsSubjects) ...[
        const SectionTitle('المواد (بدون اختيار = كل المواد)'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in allSubjects.entries)
            FilterChip(
              label: Text(e.value),
              selected: subjectIds.contains(e.key),
              onSelected: (v) => setState(() => v ? subjectIds.add(e.key) : subjectIds.remove(e.key)),
            ),
        ]),
      ],
      if (kind == ReportKind.bulletins)
        SwitchListTile(
          title: const Text('صفحة أفقية (لإظهار كل الاختبارات)'),
          value: landscape,
          onChanged: (v) => setState(() => landscape = v),
        ),
      const SizedBox(height: 24),
      FilledButton.icon(
        style: FilledButton.styleFrom(padding: const EdgeInsets.all(18)),
        icon: const Icon(Icons.print),
        label: const Text('معاينة وطباعة', style: TextStyle(fontSize: 17)),
        onPressed: classIds.isEmpty && kind != ReportKind.stats
            ? null
            : () => openReport(
                  context,
                  kind,
                  ReportOptions(
                    classIds: classIds.isEmpty ? data.sortedClasses.map((e) => e.id).toList() : classIds,
                    term: term,
                    subjectIds: subjectIds.toList(),
                    gender: gender,
                    topN: topN,
                    threshold: threshold,
                    landscape: landscape,
                  ),
                ),
      ),
      const SizedBox(height: 8),
      const Text('من شاشة المعاينة يمكنك الطباعة مباشرة، أو الحفظ PDF، أو المشاركة.',
          style: TextStyle(color: Colors.grey)),
    ]);
    if (!wide) {
      return Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: DropdownButtonFormField<ReportKind>(
            value: kind,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'التقرير', border: OutlineInputBorder()),
            items: [for (final k in ReportKind.values) DropdownMenuItem(value: k, child: Text(k.title))],
            onChanged: (v) => setState(() => kind = v!),
          ),
        ),
        Expanded(child: opts),
      ]);
    }
    return Row(children: [
      SizedBox(width: 360, child: kinds),
      const VerticalDivider(width: 1),
      Expanded(child: opts),
    ]);
  }

  IconData _icon(ReportKind k) => switch (k) {
        ReportKind.bulletins => Icons.description,
        ReportKind.classList => Icons.list_alt,
        ReportKind.ranking => Icons.format_list_numbered,
        ReportKind.resultsNoDecision => Icons.list,
        ReportKind.topN => Icons.emoji_events,
        ReportKind.failing => Icons.trending_down,
        ReportKind.below => Icons.south,
        ReportKind.detailed => Icons.table_chart,
        ReportKind.compositions => Icons.grid_on,
        ReportKind.subjectSheet => Icons.subject,
        ReportKind.blankSheet => Icons.edit_document,
        ReportKind.analysis => Icons.analytics,
        ReportKind.stats => Icons.pie_chart,
        ReportKind.orientation => Icons.alt_route,
      };
}
