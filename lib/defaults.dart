// القوالب الافتراضية (مأخوذة من قواعد بيانات Access لمدرسة موريتانية ابتدائية وثانوية)
// يمكن لكل مدرسة تعديلها كاملة من شاشة "المواد والمستويات"

import 'models.dart';

enum SchoolType { primary, secondary, both, empty }

SchoolData buildDefaultData(SchoolType type, {String schoolYear = '2025-2026'}) {
  final d = SchoolData();
  d.info.schoolYear = schoolYear;

  // ---------------- المواد ----------------
  final subjDefs = <List<String>>[
    ['ar', 'اللغة العربية', 'Arabe'],
    ['math', 'الرياضيات', 'Maths'],
    ['fr', 'اللغة الفرنسية', 'Français'],
    ['ir', 'التربية الإسلامية', 'Edu.Isl'],
    ['hg', 'التاريخ والجغرافيا', 'Hist.Géo.'],
    ['sn', 'العلوم الطبيعية', 'Sc.Nat'],
    ['pc', 'الفيزياء والكيمياء', 'Phy.Chi'],
    ['en', 'اللغة الإنكليزية', 'Anglais'],
    ['philo', 'الفلسفة', 'Philo'],
    ['ic', 'التربية المدنية', 'I C'],
    ['it', 'التكنولوجيا والمعلوماتية', 'Tec.Info'],
    ['eps', 'التربية البدنية', 'EPS'],
    ['lect', 'القراءة', 'Lecture'],
    ['ecrit', 'الكتابة', 'Écriture'],
    ['taabir', 'التعبير', 'Expression'],
    ['coran', 'القرآن الكريم', 'Coran'],
    ['aqida', 'العقيدة', 'Aqida'],
    ['ibadat', 'العبادات', 'Ibadat'],
    ['sira', 'السيرة', 'Sira'],
    ['qawaed', 'القواعد', 'Grammaire'],
    ['mahfudat', 'المحفوظات', 'Récitation'],
    ['akhlaq', 'الأخلاق', 'Morale'],
    ['decin', 'الرسم', 'Dessin'],
  ];
  if (type != SchoolType.empty) {
    for (final s in subjDefs) {
      d.subjects.add(Subject(code: s[0], nameAr: s[1], nameFr: s[2]));
    }
  }
  String sid(String code) => d.subjectByCode(code)!.id;

  // ---------------- سلالم التقديرات ----------------
  final secScale = MentionScale(name: 'تقديرات الإعدادي والثانوي', rules: [
    MentionRule(16, 'تـهـنـئـة خـاصـة'),
    MentionRule(14, 'تـهـنـئـة'),
    MentionRule(13, 'تـشـجـيـع'),
    MentionRule(11.5, 'لـوحـة شـرف'),
    MentionRule(10, 'مـقـبـول'),
  ]);
  final primScale = MentionScale(name: 'تقديرات الابتدائي', rules: [
    MentionRule(15, 'بتقدير ممتاز'),
    MentionRule(13, 'بتقدير جيد جدا'),
    MentionRule(12, 'بتقدير جيد'),
    MentionRule(11, 'بتقدير حسن'),
    MentionRule(9.5, 'بتقدير مقبول'),
    MentionRule(8, ''),
    MentionRule(0, 'بحاجة لعناية خاصة'),
  ]);
  d.mentionScales.addAll([secScale, primScale]);
  if (type == SchoolType.empty) return d;

  // ---------------- الابتدائي ----------------
  if (type == SchoolType.primary || type == SchoolType.both) {
    for (var n = 1; n <= 6; n++) {
      final big = n > 4;
      final m = <String, double>{
        'ar': big ? 50 : 40,
        'ir': 20,
        'hg': big ? 20 : 10,
        'ic': 10,
        'math': big ? 50 : 30,
        'fr': big ? 30 : 20,
        'sn': big ? 20 : 10,
        'lect': big ? 0 : 10,
        'ecrit': big ? 0 : 10,
        'taabir': big ? 0 : (n > 1 ? 10 : 5),
        'coran': big ? 0 : 10,
        'aqida': big ? 0 : 10,
        'ibadat': big ? 0 : 10,
        'qawaed': big ? 0 : (n > 2 ? 10 : 0),
        'mahfudat': n > 2 ? 0 : (n > 1 ? 10 : 5),
        'decin': big ? 0 : 10,
        'eps': big ? 0 : 10,
      };
      final lv = Level(
        name: '${n}AF',
        cycleLabel: 'الابتدائي',
        scheme: Scheme.points,
        mode: CalcMode.independent,
        devoirsPerTerm: 0,
        compWeightIndep: 1,
        devWeight: 0,
        passMark: 9.5,
        condMark: 9,
        passLabel: 'ناجح(ة)',
        condLabel: 'ناجح(ة) ملحق(ة)',
        failLabel: 'راسب(ة)',
        mentionScaleId: primScale.id,
        rankMode: RankMode.topN,
        rankValue: 3,
      );
      m.forEach((code, max) {
        if (max > 0) lv.subjects.add(LevelSubject(subjectId: sid(code), coef: max, maxMark: max));
      });
      d.levels.add(lv);
    }
  }

  // ---------------- الإعدادي والثانوي ----------------
  if (type == SchoolType.secondary || type == SchoolType.both) {
    // الضوارب كما في قواعد Access الأصلية
    final coefs = <String, Map<String, double>>{
      '1AS': {'ar': 5, 'math': 6, 'fr': 4, 'ir': 3, 'hg': 1, 'sn': 2, 'en': 2, 'ic': 1, 'it': 2},
      '2AS': {'ar': 5, 'math': 6, 'fr': 4, 'ir': 3, 'hg': 1, 'sn': 2, 'en': 2, 'ic': 1, 'pc': 1},
      '3AS': {'ar': 5, 'math': 5, 'fr': 3, 'ir': 3, 'hg': 2, 'sn': 2, 'en': 1, 'ic': 1, 'pc': 2},
      '4AS': {'ar': 5, 'math': 5, 'fr': 3, 'ir': 3, 'hg': 2, 'sn': 2, 'en': 1, 'ic': 1, 'pc': 2},
      '5C': {'ar': 3, 'math': 6, 'fr': 3, 'ir': 2, 'hg': 2, 'sn': 3, 'pc': 5, 'en': 2, 'philo': 2, 'ic': 1},
      '5D': {'ar': 3, 'math': 4, 'fr': 3, 'ir': 2, 'hg': 2, 'sn': 6, 'pc': 4, 'en': 2, 'philo': 2, 'ic': 1},
      '6C': {'ar': 2, 'math': 7, 'fr': 2, 'ir': 2, 'hg': 2, 'sn': 3, 'pc': 6, 'en': 2, 'philo': 2, 'ic': 1},
      '6D': {'ar': 2, 'math': 4, 'fr': 2, 'ir': 2, 'hg': 2, 'sn': 6, 'pc': 6, 'en': 2, 'philo': 2, 'ic': 1},
      '7C': {'ar': 2, 'math': 8, 'fr': 2, 'ir': 2, 'hg': 2, 'sn': 3, 'pc': 7, 'en': 2, 'philo': 2, 'ic': 1},
      '7D': {'ar': 2, 'math': 6, 'fr': 2, 'ir': 2, 'hg': 2, 'sn': 8, 'pc': 7, 'en': 2, 'philo': 2, 'ic': 1},
      '7O': {'ar': 6, 'math': 2, 'fr': 2, 'ir': 6, 'hg': 3, 'sn': 4, 'en': 2, 'philo': 4, 'ic': 1},
    };
    final altNames7O = {'sn': 'التعليق على القرآن والحديث', 'ir': 'التشريع الإسلامي', 'philo': 'الفكر الإسلامي'};
    coefs.forEach((name, m) {
      final college = name.contains('AS');
      final lv = Level(
        name: name,
        cycleLabel: college ? 'الإعدادي' : 'الثانوي',
        scheme: Scheme.coef,
        mode: CalcMode.cumulative,
        devoirsPerTerm: 2,
        compWeights: [1, 2, 3],
        devWeight: 3,
        passMark: college ? 9 : 9.5,
        passLabel: 'ناجح(ة)',
        failLabel: 'راسب(ة)',
        mentionScaleId: secScale.id,
        rankMode: RankMode.minAverage,
        rankValue: 10,
      );
      m.forEach((code, c) {
        lv.subjects.add(LevelSubject(
            subjectId: sid(code), coef: c, maxMark: 20, altNameAr: name == '7O' ? altNames7O[code] : null));
      });
      d.levels.add(lv);
    });

    // التوجيه بعد السنة الرابعة إعدادية
    d.orientations.addAll([
      OrientationProfile(name: 'الرياضيات C', levelName: '4AS', weights: {
        'ar': 3, 'fr': 3, 'en': 2, 'ir': 2, 'math': 8, 'pc': 7, 'sn': 4}),
      OrientationProfile(name: 'العلوم الطبيعية D', levelName: '4AS', weights: {
        'ar': 2, 'fr': 2, 'en': 2, 'ir': 2, 'math': 6, 'pc': 7, 'sn': 8}),
      OrientationProfile(name: 'الآداب العصرية A', levelName: '4AS', weights: {
        'ar': 6, 'fr': 6, 'en': 4, 'ir': 2, 'hg': 4, 'math': 2}),
      OrientationProfile(name: 'الآداب الأصلية O', levelName: '4AS', weights: {
        'ar': 6, 'fr': 2, 'ir': 4, 'math': 2, 'sn': 2, 'hg': 3}),
    ]);
  }
  return d;
}
