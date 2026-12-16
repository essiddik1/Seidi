import 'package:flutter/material.dart';

import '../engine.dart';
import 'common.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<int> onGo;
  const DashboardScreen({super.key, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final t = store.term;
    final eng = store.engine;
    int evaluated = 0, passed = 0;
    final rows = <DataRow>[];
    for (final k in data.sortedClasses) {
      final rs = eng.classResults(k.id, t).where((r) => r.average != null).toList();
      final p = rs.where((r) => r.status == Status.pass || r.status == Status.cond).length;
      evaluated += rs.length;
      passed += p;
      final avg = rs.isEmpty ? null : rs.map((r) => r.average!).reduce((a, b) => a + b) / rs.length;
      rows.add(DataRow(cells: [
        DataCell(Text(k.name, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(data.level(k.levelId)?.name ?? '')),
        DataCell(Text('${data.studentsOf(k.id).length}')),
        DataCell(Text('${rs.length}')),
        DataCell(Text('$p')),
        DataCell(Text(rs.isEmpty ? '-' : '${fmt(100 * p / rs.length, 1)}%')),
        DataCell(Text(fmt(avg))),
      ]));
    }
    Widget card(IconData i, String label, String value, int go) => SizedBox(
          width: 210,
          child: Card(
            child: InkWell(
              onTap: () => onGo(go),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Icon(i, size: 36, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(value, style: Theme.of(context).textTheme.headlineSmall),
                      Text(label),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('مرحبا بك في برنامج سيدي لإعداد كشوف الدرجات',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text('${data.info.termName(t)} — ${data.info.schoolYear}'),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        card(Icons.class_outlined, 'الأقسام', '${data.classes.length}', 1),
        card(Icons.people_outline, 'التلاميذ', '${data.students.length}', 1),
        card(Icons.fact_check_outlined, 'الممتحنون', '$evaluated', 3),
        card(Icons.emoji_events_outlined, 'نسبة النجاح',
            evaluated == 0 ? '-' : '${fmt(100 * passed / evaluated, 1)}%', 3),
      ]),
      const SectionTitle('خطوات العمل'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _step(context, '1', 'أدخل معلومات المدرسة والشعار', () => onGo(7)),
        _step(context, '2', 'راجع المواد والضوارب لكل مستوى', () => onGo(6)),
        _step(context, '3', 'أنشئ الأقسام وأدخل التلاميذ أو استوردهم من Excel', () => onGo(1)),
        _step(context, '4', 'صدّر قوالب Excel للأساتذة ثم استوردها، أو أدخل الدرجات مباشرة', () => onGo(5)),
        _step(context, '5', 'اطبع الكشوف والتقارير', () => onGo(4)),
      ]),
      if (rows.isNotEmpty) ...[
        const SectionTitle('ملخص الأقسام'),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(columns: const [
              DataColumn(label: Text('القسم')),
              DataColumn(label: Text('المستوى')),
              DataColumn(label: Text('المسجلون'), numeric: true),
              DataColumn(label: Text('الممتحنون'), numeric: true),
              DataColumn(label: Text('الناجحون'), numeric: true),
              DataColumn(label: Text('النسبة'), numeric: true),
              DataColumn(label: Text('معدل القسم'), numeric: true),
            ], rows: rows),
          ),
        ),
      ],
      if (store.lastError != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(store.lastError!, style: const TextStyle(color: Colors.red)),
        ),
    ]);
  }

  Widget _step(BuildContext context, String n, String text, VoidCallback onTap) => SizedBox(
        width: 300,
        child: Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(n)),
            title: Text(text),
            onTap: onTap,
            trailing: const Icon(Icons.chevron_left),
          ),
        ),
      );
}
