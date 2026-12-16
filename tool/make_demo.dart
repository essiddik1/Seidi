// يولد ملف سنة تجريبيا بأسماء وهمية ودرجات عشوائية واقعية لتجربة البرنامج.
// الاستعمال: dart run tool/make_demo.dart [مسار_الملف_الناتج.seidi]

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:seidi/defaults.dart';
import 'package:seidi/models.dart';

void main(List<String> args) {
  final out = args.isNotEmpty ? args.first : 'مدرسة تجريبية — 2025-2026.seidi';
  final r = Random(2026);
  final d = buildDefaultData(SchoolType.both);
  d.info
    ..nameAr = 'مجمع مدارس النموذج الحرة'
    ..nameFr = 'Complexe Scolaire Modèle'
    ..city = 'نواكشوط'
    ..schoolYear = '2025-2026'
    ..currentTerm = 3
    ..signatureDates = ['20-01-2026', '10-04-2026', '25-06-2026'];

  const boys = ['محمد', 'أحمد', 'سيدي', 'عبد الله', 'محمد الأمين', 'الشيخ', 'إبراهيم', 'يحيى', 'عمر', 'محمد المختار', 'الحسن', 'إسلم'];
  const girls = ['فاطمة', 'مريم', 'عائشة', 'خديجة', 'آمنة', 'زينب', 'لالة', 'السالكة', 'أم كلثوم', 'مكفولة', 'النها', 'خدي'];
  const fathers = ['محمد', 'أحمد', 'عبد الرحمن', 'سيدي محمد', 'الشيخ', 'محمدن', 'إبراهيم', 'المصطفى', 'عبد الله', 'الطالب', 'محمد فال', 'الداه'];
  const boysFr = ['Mohamed', 'Ahmed', 'Sidi', 'Abdallahi', 'Mohamed Lemine', 'Cheikh', 'Brahim', 'Yahya', 'Oumar', 'Mohamed Moctar', 'El Hacen', 'Islem'];
  const girlsFr = ['Fatimetou', 'Mariem', 'Aichetou', 'Khadijetou', 'Aminetou', 'Zeinebou', 'Lalla', 'Saleka', 'Oumoukelthoum', 'Mekfoula', 'Enha', 'Khaddi'];
  const fathersFr = ['Mohamed', 'Ahmed', 'Abderrahmane', 'Sidi Mohamed', 'Cheikh', 'Mohameden', 'Brahim', 'Moustapha', 'Abdallahi', 'Taleb', 'Mohamed Vall', 'Dah'];

  double gauss() => (r.nextDouble() + r.nextDouble() + r.nextDouble() - 1.5) * 2; // ~N(0,1)
  double clamp2(double v, double max) => ((v.clamp(0, max)) * 4).roundToDouble() / 4; // أرباع

  for (final ln in ['3AF', '6AF', '1AS', '4AS', '7D']) {
    final lv = d.levelByName(ln)!;
    final k = SchoolClass(name: '${ln}1', levelId: lv.id, teacher: 'الأستاذ أحمد ولد محمد');
    d.classes.add(k);
    for (var i = 1; i <= 20; i++) {
      final girl = r.nextBool();
      final a = r.nextInt(12), b = r.nextInt(12);
      final st = Student(
        classId: k.id,
        number: i,
        name: '${girl ? girls[a] : boys[a]} ${girl ? 'بنت' : 'ولد'} ${fathers[b]}',
        nameFr: '${girl ? girlsFr[a] : boysFr[a]} ${girl ? 'Mint' : 'Ould'} ${fathersFr[b]}',
        gender: girl ? 'F' : 'M',
        matricule: '${ln.hashCode.abs() % 900 + 100}${i.toString().padLeft(3, '0')}',
        birthPlace: 'نواكشوط',
        contact: '${22 + r.nextInt(25)}${r.nextInt(900000) + 100000}',
      );
      d.students.add(st);
      final ability = 11.5 + gauss() * 3; // مستوى التلميذ على 20
      for (final ls in lv.subjects) {
        final subj = ability + gauss() * 1.5;
        for (var t = 1; t <= 3; t++) {
          final g = d.gradeOrCreate(st.id, ls.subjectId, t);
          final v = (subj + gauss() * 1.5) / 20 * ls.maxMark;
          g.comp = clamp2(v, ls.maxMark);
          for (var j = 0; j < lv.devoirsPerTerm; j++) {
            g.setDev(j, clamp2(subj + 1 + gauss() * 2, 20));
          }
        }
      }
    }
  }
  File(out).writeAsStringSync(jsonEncode(d.toJson()));
  stdout.writeln('OK ${d.students.length} students -> $out');
}
