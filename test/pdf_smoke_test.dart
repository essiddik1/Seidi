// يولد كل التقارير على بيانات تجريبية للتأكد من أنها تعمل (وتحفظ في SEIDI_OUT إن وجد)

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:seidi/defaults.dart';
import 'package:seidi/excel_io.dart';
import 'package:seidi/models.dart';
import 'package:seidi/pdf_reports.dart';

SchoolData demo() {
  final d = buildDefaultData(SchoolType.both);
  d.info
    ..nameAr = 'مدرسة النموذج الحرة'
    ..nameFr = 'École Modèle'
    ..city = 'نواكشوط'
    ..signatureDates = ['20-01-2026', '10-04-2026', '25-06-2026'];
  var seed = 7;
  double rnd(double max) {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return ((seed % 1000) / 1000 * max * 2).roundToDouble() / 2;
  }

  for (final ln in ['1AS', '7D', '5AF', '2AF']) {
    final lv = d.levelByName(ln)!;
    final k = SchoolClass(name: '${ln}1', levelId: lv.id, teacher: 'الأستاذ محمد');
    d.classes.add(k);
    for (var i = 1; i <= 25; i++) {
      final st = Student(classId: k.id, number: i, name: 'التلميذ رقم $i ولد فلان', gender: i.isEven ? 'F' : 'M', contact: '2222$i');
      d.students.add(st);
      for (final ls in lv.subjects) {
        for (var t = 1; t <= 3; t++) {
          final g = d.gradeOrCreate(st.id, ls.subjectId, t);
          g.comp = rnd(ls.maxMark).clamp(0, ls.maxMark).toDouble();
          for (var j = 0; j < lv.devoirsPerTerm; j++) {
            g.setDev(j, rnd(20).clamp(0, 20).toDouble());
          }
        }
      }
    }
  }
  return d;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['SEIDI_OUT'];

  test('كل التقارير تولد بدون أخطاء', () async {
    final d = demo();
    final r = PdfReports(d);
    final ids = d.classes.map((e) => e.id).toList();
    for (final kind in ReportKind.values) {
      for (final t in [1, 3]) {
        final bytes = await r.build(kind, ReportOptions(classIds: ids, term: t));
        expect(bytes.length, greaterThan(1000), reason: kind.name);
        if (out != null) File('$out/${kind.name}_t$t.pdf').writeAsBytesSync(bytes);
      }
    }
  });

  test('Excel: نسخة كاملة ثم استيراد', () {
    final d = demo();
    final io = ExcelIO(d);
    final full = io.exportFull();
    final back = ExcelIO.importFull(full);
    expect(back.students.length, d.students.length);
    expect(back.levels.length, d.levels.length);
    var n1 = 0, n2 = 0;
    for (final m in d.grades.values) {
      for (final t in m.values) {
        n1 += t.length;
      }
    }
    for (final m in back.grades.values) {
      for (final t in m.values) {
        n2 += t.length;
      }
    }
    expect(n2, n1);
    if (out != null) {
      File('$out/full.xlsx').writeAsBytesSync(full);
      File('$out/results.xlsx').writeAsBytesSync(io.exportResults(d.classes.map((e) => e.id).toList(), 3));
    }
  });

  test('Excel: قالب الأساتذة ثم استيراده', () {
    final d = demo();
    final k = d.classes.first;
    final lv = d.level(k.levelId)!;
    final subj = lv.subjects.first.subjectId;
    final st = d.studentsOf(k.id).first;
    d.grades.clear();
    final io = ExcelIO(d);
    final tpl = io.teacherTemplate([k.id], [subj], 2);
    if (out != null) File('$out/template.xlsx').writeAsBytesSync(tpl);
    // تعبئة القالب برمجيا كما يفعل الأستاذ
    final rep0 = io.importTeacher(tpl);
    expect(rep0.grades, 0);
    final students = io.exportStudents([k.id]);
    final rep = io.importStudents(students);
    expect(rep.updated, d.studentsOf(k.id).length);
    expect(st.name.isNotEmpty, true);
  });
}
