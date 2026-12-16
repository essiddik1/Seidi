// يقارن نتائج محرك "سيدي" بالنتائج المحسوبة في قواعد Access الأصلية.
// يتطلب ملفات TSV مصدرة من جدول notes، مسارها في المتغير SEIDI_TSV_DIR
// (لا تُرفق بيانات التلاميذ الحقيقية مع المشروع).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:seidi/defaults.dart';
import 'package:seidi/engine.dart';
import 'package:seidi/models.dart';

List<Map<String, String>> readTsv(String path) {
  final lines = File(path).readAsLinesSync();
  final h = lines.first.replaceFirst('﻿', '').split('\t');
  return [
    for (final l in lines.skip(1))
      {for (var i = 0; i < h.length; i++) h[i]: i < l.split('\t').length ? l.split('\t')[i] : ''}
  ];
}

void main() {
  final dir = Platform.environment['SEIDI_TSV_DIR'];
  final skip = dir == null ? 'SEIDI_TSV_DIR غير محدد' : null;

  test('الثانوي: المعدل السنوي يطابق Access', () {
    final rows = readTsv('$dir/notes_sec3.accdb.tsv');
    final d = buildDefaultData(SchoolType.secondary);
    // كما في Access: مادة المعلوماتية متاحة لكل الأقسام بضارب 2 إذا وجدت درجاتها
    final it = d.subjectByCode('it')!;
    for (final lv in d.levels) {
      if (!lv.subjects.any((s) => s.subjectId == it.id)) lv.subjects.add(LevelSubject(subjectId: it.id, coef: 2));
    }
    final rx = RegExp(r'^([a-z]+)_(comp|dev)(\d)$');
    for (final r in rows) {
      final cname = r['classe']!;
      var k = d.classByName(cname);
      if (k == null) {
        k = SchoolClass(name: cname, levelId: d.guessLevel(cname)!.id);
        d.classes.add(k);
      }
      final st = Student(id: r['id_database'], classId: k.id, number: int.tryParse(r['no_appel']!) ?? 0, name: r['nom']!);
      d.students.add(st);
      r.forEach((key, v) {
        final m = rx.firstMatch(key);
        if (m == null || v.trim().isEmpty) return;
        final subj = d.subjectByCode(m.group(1)!);
        if (subj == null) return;
        final idx = int.parse(m.group(3)!);
        final x = double.parse(v.replaceAll(',', '.'));
        if (m.group(2) == 'comp') {
          d.gradeOrCreate(st.id, subj.id, idx).comp = x;
        } else {
          d.gradeOrCreate(st.id, subj.id, idx).setDev(0, x);
        }
      });
    }
    final e = Engine(d);
    var checked = 0, bad = 0;
    for (final k in d.classes) {
      for (final res in e.classResults(k.id, 3)) {
        final row = rows.firstWhere((x) => x['id_database'] == res.student.id);
        final expected = double.tryParse((row['moyenne_trim2'] ?? '').replaceAll(',', '.'));
        if (expected == null) continue;
        checked++;
        if (res.average == null || (res.average! - expected).abs() > 0.01) {
          bad++;
          if (bad < 10) print('${k.name} ${res.student.number}: seidi=${res.average} access=$expected');
        }
      }
    }
    print('ثانوي: تمت مقارنة $checked تلميذ، الاختلافات: $bad');
    expect(checked, greaterThan(100));
    expect(bad, 0);
  }, skip: skip);

  test('الابتدائي: معدل الفصل يطابق Access', () {
    final rows = readTsv('$dir/notes_prim2.accdb.tsv');
    final d = buildDefaultData(SchoolType.primary);
    for (final r in rows) {
      final cname = r['classe']!;
      var k = d.classByName(cname);
      if (k == null) {
        k = SchoolClass(name: cname, levelId: d.guessLevel(cname)!.id);
        d.classes.add(k);
      }
      final st = Student(id: r['id_database'], classId: k.id, number: int.tryParse(r['no_appel']!) ?? 0, name: r['nom']!);
      d.students.add(st);
      r.forEach((key, v) {
        if (!key.endsWith('_comp3') || v.trim().isEmpty) return;
        final subj = d.subjectByCode(key.replaceAll('_comp3', ''));
        if (subj == null) return;
        d.gradeOrCreate(st.id, subj.id, 2).comp = double.parse(v.replaceAll(',', '.'));
      });
    }
    final e = Engine(d);
    var checked = 0, bad = 0;
    for (final k in d.classes) {
      for (final res in e.classResults(k.id, 2)) {
        final row = rows.firstWhere((x) => x['id_database'] == res.student.id);
        final expected = double.tryParse((row['m_sur_20'] ?? '').replaceAll(',', '.'));
        if (expected == null) continue;
        checked++;
        final decOk = res.decision == row['decision'];
        final menOk = res.mention.trim().replaceAll(RegExp(r'\s+'), ' ') ==
            (row['mention'] ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
        if (res.average == null || (res.average! - expected).abs() > 0.01 || !decOk || !menOk) {
          bad++;
          if (bad < 10) {
            print('${k.name} ${res.student.number}: ${res.average} ${res.decision} ${res.mention} | '
                'access=$expected ${row['decision']} ${row['mention']}');
          }
        }
      }
    }
    print('ابتدائي: تمت مقارنة $checked تلميذ، الاختلافات: $bad');
    expect(checked, greaterThan(50));
    expect(bad, 0);
  }, skip: skip);
}
