// نماذج البيانات لبرنامج "سيدي"
// كل البيانات تحفظ في ملف JSON واحد لكل سنة دراسية (امتداد .seidi)

import 'dart:math';

String newId() {
  final r = Random();
  return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      r.nextInt(1 << 30).toRadixString(36);
}

double? _d(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '.'));
}

List<double> _dl(dynamic v, List<double> def) {
  if (v is List) return v.map((e) => _d(e) ?? 0).toList();
  return List.of(def);
}

/// نظام الحساب
/// coef  : معدلات على 20 مضروبة في الضوارب (الإعدادي والثانوي)
/// points: مجموع الدرجات مقسوم على مجموع الدرجات القصوى (الابتدائي)
enum Scheme { coef, points }

/// طريقة الحساب عبر الفصول
/// cumulative : تراكمي (الامتحان1×1 + الامتحان2×2 + الامتحان3×3 + م.الاختبارات×3)
/// independent: كل فصل مستقل، والمعدل السنوي = متوسط معدلات الفصول
enum CalcMode { cumulative, independent }

/// متى تظهر الرتبة في كشف الدرجات
enum RankMode { always, minAverage, topN, never }

class Subject {
  String id;
  String code; // رمز قصير مثل math, ar, fr (يستخدم في الاستيراد من Access)
  String nameAr;
  String nameFr;
  Subject({String? id, required this.code, required this.nameAr, this.nameFr = ''})
      : id = id ?? newId();

  Map<String, dynamic> toJson() => {'id': id, 'code': code, 'nameAr': nameAr, 'nameFr': nameFr};
  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
      id: j['id'], code: j['code'] ?? '', nameAr: j['nameAr'] ?? '', nameFr: j['nameFr'] ?? '');
}

class LevelSubject {
  String subjectId;
  double coef; // الضارب (في نظام الدرجات يساوي الدرجة القصوى)
  double maxMark; // الدرجة القصوى للمادة (20 عادة)
  String? altNameAr; // اسم بديل للمادة في هذا المستوى (اختياري)
  LevelSubject({required this.subjectId, this.coef = 1, this.maxMark = 20, this.altNameAr});

  Map<String, dynamic> toJson() =>
      {'subjectId': subjectId, 'coef': coef, 'maxMark': maxMark, if (altNameAr != null) 'altNameAr': altNameAr};
  factory LevelSubject.fromJson(Map<String, dynamic> j) => LevelSubject(
      subjectId: j['subjectId'],
      coef: _d(j['coef']) ?? 1,
      maxMark: _d(j['maxMark']) ?? 20,
      altNameAr: (j['altNameAr'] as String?)?.isEmpty == true ? null : j['altNameAr']);
}

class MentionRule {
  double min;
  String label;
  MentionRule(this.min, this.label);
  Map<String, dynamic> toJson() => {'min': min, 'label': label};
  factory MentionRule.fromJson(Map<String, dynamic> j) => MentionRule(_d(j['min']) ?? 0, j['label'] ?? '');
}

class MentionScale {
  String id;
  String name;
  List<MentionRule> rules;
  MentionScale({String? id, required this.name, required this.rules}) : id = id ?? newId();

  String labelFor(double? avg) {
    if (avg == null) return '';
    final sorted = [...rules]..sort((a, b) => b.min.compareTo(a.min));
    for (final r in sorted) {
      if (avg >= r.min - 1e-9) return r.label;
    }
    return '';
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'rules': rules.map((e) => e.toJson()).toList()};
  factory MentionScale.fromJson(Map<String, dynamic> j) => MentionScale(
      id: j['id'],
      name: j['name'] ?? '',
      rules: ((j['rules'] as List?) ?? []).map((e) => MentionRule.fromJson(e)).toList());
}

class Level {
  String id;
  String name; // مثل 1AS أو 5AF أو 7D
  String cycleLabel; // الابتدائي، الإعدادي، الثانوي
  Scheme scheme;
  CalcMode mode;
  int devoirsPerTerm; // عدد الاختبارات في كل فصل (0 = بدون اختبارات)
  List<double> compWeights; // أوزان الامتحانات في الحساب التراكمي (لكل فصل)
  double devWeight; // وزن معدل الاختبارات
  double compWeightIndep; // وزن الامتحان في الحساب المستقل
  List<double> termWeights; // أوزان الفصول في المعدل السنوي (الحساب المستقل)
  double passMark; // معدل النجاح
  double? condMark; // معدل النجاح المشروط (ملحق) - اختياري
  String passLabel;
  String condLabel;
  String failLabel;
  String mentionScaleId;
  RankMode rankMode;
  double rankValue; // الحد الأدنى للمعدل أو عدد الأوائل
  List<LevelSubject> subjects;

  Level({
    String? id,
    required this.name,
    this.cycleLabel = '',
    this.scheme = Scheme.coef,
    this.mode = CalcMode.cumulative,
    this.devoirsPerTerm = 2,
    List<double>? compWeights,
    this.devWeight = 3,
    this.compWeightIndep = 2,
    List<double>? termWeights,
    this.passMark = 10,
    this.condMark,
    this.passLabel = 'ناجح(ة)',
    this.condLabel = 'ناجح(ة) ملحق(ة)',
    this.failLabel = 'راسب(ة)',
    this.mentionScaleId = '',
    this.rankMode = RankMode.always,
    this.rankValue = 10,
    List<LevelSubject>? subjects,
  })  : id = id ?? newId(),
        compWeights = compWeights ?? [1, 2, 3],
        termWeights = termWeights ?? [1, 1, 1],
        subjects = subjects ?? [];

  double compWeight(int term) =>
      term - 1 < compWeights.length ? compWeights[term - 1] : (compWeights.isEmpty ? 1 : compWeights.last);
  double termWeight(int term) =>
      term - 1 < termWeights.length ? termWeights[term - 1] : 1;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cycleLabel': cycleLabel,
        'scheme': scheme.name,
        'mode': mode.name,
        'devoirsPerTerm': devoirsPerTerm,
        'compWeights': compWeights,
        'devWeight': devWeight,
        'compWeightIndep': compWeightIndep,
        'termWeights': termWeights,
        'passMark': passMark,
        'condMark': condMark,
        'passLabel': passLabel,
        'condLabel': condLabel,
        'failLabel': failLabel,
        'mentionScaleId': mentionScaleId,
        'rankMode': rankMode.name,
        'rankValue': rankValue,
        'subjects': subjects.map((e) => e.toJson()).toList(),
      };

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        id: j['id'],
        name: j['name'] ?? '',
        cycleLabel: j['cycleLabel'] ?? '',
        scheme: Scheme.values.firstWhere((e) => e.name == j['scheme'], orElse: () => Scheme.coef),
        mode: CalcMode.values.firstWhere((e) => e.name == j['mode'], orElse: () => CalcMode.cumulative),
        devoirsPerTerm: (j['devoirsPerTerm'] as num?)?.toInt() ?? 2,
        compWeights: _dl(j['compWeights'], [1, 2, 3]),
        devWeight: _d(j['devWeight']) ?? 3,
        compWeightIndep: _d(j['compWeightIndep']) ?? 2,
        termWeights: _dl(j['termWeights'], [1, 1, 1]),
        passMark: _d(j['passMark']) ?? 10,
        condMark: _d(j['condMark']),
        passLabel: j['passLabel'] ?? 'ناجح(ة)',
        condLabel: j['condLabel'] ?? 'ناجح(ة) ملحق(ة)',
        failLabel: j['failLabel'] ?? 'راسب(ة)',
        mentionScaleId: j['mentionScaleId'] ?? '',
        rankMode: RankMode.values.firstWhere((e) => e.name == j['rankMode'], orElse: () => RankMode.always),
        rankValue: _d(j['rankValue']) ?? 10,
        subjects: ((j['subjects'] as List?) ?? []).map((e) => LevelSubject.fromJson(e)).toList(),
      );
}

class SchoolClass {
  String id;
  String name; // مثل 1AS1
  String levelId;
  String teacher; // معلم/أستاذ القسم الرئيسي (اختياري)
  SchoolClass({String? id, required this.name, required this.levelId, this.teacher = ''})
      : id = id ?? newId();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'levelId': levelId, 'teacher': teacher};
  factory SchoolClass.fromJson(Map<String, dynamic> j) =>
      SchoolClass(id: j['id'], name: j['name'] ?? '', levelId: j['levelId'] ?? '', teacher: j['teacher'] ?? '');
}

class Student {
  String id;
  String classId;
  int number; // رقم النداء
  String name;
  String nameFr;
  String matricule; // الرقم المدرسي / الرقم الوطني
  String nni;
  String birthDate;
  String birthPlace;
  String gender; // M / F / ''
  String contact; // عنوان الوكيل / الهاتف
  String decisionOverride; // قرار يدوي (مثلا: مطرود) - فارغ = تلقائي

  Student({
    String? id,
    required this.classId,
    required this.number,
    required this.name,
    this.nameFr = '',
    this.matricule = '',
    this.nni = '',
    this.birthDate = '',
    this.birthPlace = '',
    this.gender = '',
    this.contact = '',
    this.decisionOverride = '',
  }) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
        'id': id,
        'classId': classId,
        'number': number,
        'name': name,
        'nameFr': nameFr,
        'matricule': matricule,
        'nni': nni,
        'birthDate': birthDate,
        'birthPlace': birthPlace,
        'gender': gender,
        'contact': contact,
        'decisionOverride': decisionOverride,
      };

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: j['id'],
        classId: j['classId'] ?? '',
        number: (j['number'] as num?)?.toInt() ?? 0,
        name: j['name'] ?? '',
        nameFr: j['nameFr'] ?? '',
        matricule: j['matricule'] ?? '',
        nni: j['nni'] ?? '',
        birthDate: j['birthDate'] ?? '',
        birthPlace: j['birthPlace'] ?? '',
        gender: j['gender'] ?? '',
        contact: j['contact'] ?? '',
        decisionOverride: j['decisionOverride'] ?? '',
      );
}

/// درجات مادة واحدة لتلميذ في فصل واحد
class TermGrade {
  List<double?> devs;
  double? comp;
  String remark;
  TermGrade({List<double?>? devs, this.comp, this.remark = ''}) : devs = devs ?? [];

  bool get isEmpty => comp == null && devs.every((e) => e == null) && remark.isEmpty;

  double? dev(int i) => i < devs.length ? devs[i] : null;
  void setDev(int i, double? v) {
    while (devs.length <= i) {
      devs.add(null);
    }
    devs[i] = v;
    while (devs.isNotEmpty && devs.last == null) {
      devs.removeLast();
    }
  }

  Map<String, dynamic> toJson() => {
        if (devs.isNotEmpty) 'd': devs,
        if (comp != null) 'c': comp,
        if (remark.isNotEmpty) 'r': remark,
      };
  factory TermGrade.fromJson(Map<String, dynamic> j) => TermGrade(
        devs: ((j['d'] as List?) ?? []).map((e) => _d(e)).toList(),
        comp: _d(j['c']),
        remark: j['r'] ?? '',
      );
}

class OrientationProfile {
  String id;
  String name; // مثل: شعبة الرياضيات C
  String levelName; // المستوى المعني (مثل 4AS) - فارغ = كل المستويات
  Map<String, double> weights; // رمز المادة -> الضارب
  OrientationProfile({String? id, required this.name, this.levelName = '', Map<String, double>? weights})
      : id = id ?? newId(),
        weights = weights ?? {};
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'levelName': levelName, 'weights': weights};
  factory OrientationProfile.fromJson(Map<String, dynamic> j) => OrientationProfile(
        id: j['id'],
        name: j['name'] ?? '',
        levelName: j['levelName'] ?? '',
        weights: ((j['weights'] as Map?) ?? {}).map((k, v) => MapEntry(k.toString(), _d(v) ?? 0)),
      );
}

class SchoolInfo {
  String nameAr;
  String nameFr;
  String headerAr; // الترويسة اليمنى (بالعربية) متعددة الأسطر
  String headerFr; // الترويسة اليسرى (بالفرنسية)
  String motto; // شرف - إخاء - عدل
  String city;
  String schoolYear;
  int termCount;
  int currentTerm;
  List<String> termNames;
  List<String> signatureDates; // تاريخ التوقيع لكل فصل
  String directorLabel;
  String teacherLabel;
  String logoBase64; // شعار المدرسة
  bool showFrench; // إظهار النصوص الفرنسية في الكشوف
  bool showDecisionBoxes; // إظهار خانات القرار في كشف الفصل الأخير
  String footerNote;

  SchoolInfo({
    this.nameAr = 'اسم المدرسة',
    this.nameFr = 'Nom de l\'école',
    this.headerAr = 'الجمهورية الإسلامية الموريتانية\nوزارة التهذيب الوطني وإصلاح النظام التعليمي',
    this.headerFr = 'République Islamique de Mauritanie\nMinistère de l\'Éducation Nationale et de la Réforme du Système Éducatif',
    this.motto = 'شرف - إخاء - عدل',
    this.city = '',
    this.schoolYear = '2025-2026',
    this.termCount = 3,
    this.currentTerm = 1,
    List<String>? termNames,
    List<String>? signatureDates,
    this.directorLabel = 'توقيع وختم المدير',
    this.teacherLabel = 'توقيع المعلم',
    this.logoBase64 = '',
    this.showFrench = true,
    this.showDecisionBoxes = true,
    this.footerNote = '',
  })  : termNames = termNames ?? ['الفصل الأول', 'الفصل الثاني', 'الفصل الثالث'],
        signatureDates = signatureDates ?? ['', '', ''];

  String termName(int t) => t - 1 < termNames.length && termNames[t - 1].isNotEmpty ? termNames[t - 1] : 'الفصل $t';
  String signDate(int t) => t - 1 < signatureDates.length ? signatureDates[t - 1] : '';

  Map<String, dynamic> toJson() => {
        'nameAr': nameAr,
        'nameFr': nameFr,
        'headerAr': headerAr,
        'headerFr': headerFr,
        'motto': motto,
        'city': city,
        'schoolYear': schoolYear,
        'termCount': termCount,
        'currentTerm': currentTerm,
        'termNames': termNames,
        'signatureDates': signatureDates,
        'directorLabel': directorLabel,
        'teacherLabel': teacherLabel,
        'logoBase64': logoBase64,
        'showFrench': showFrench,
        'showDecisionBoxes': showDecisionBoxes,
        'footerNote': footerNote,
      };

  factory SchoolInfo.fromJson(Map<String, dynamic> j) => SchoolInfo(
        nameAr: j['nameAr'] ?? '',
        nameFr: j['nameFr'] ?? '',
        headerAr: j['headerAr'] ?? '',
        headerFr: j['headerFr'] ?? '',
        motto: j['motto'] ?? '',
        city: j['city'] ?? '',
        schoolYear: j['schoolYear'] ?? '',
        termCount: (j['termCount'] as num?)?.toInt() ?? 3,
        currentTerm: (j['currentTerm'] as num?)?.toInt() ?? 1,
        termNames: ((j['termNames'] as List?) ?? []).map((e) => e.toString()).toList(),
        signatureDates: ((j['signatureDates'] as List?) ?? []).map((e) => e.toString()).toList(),
        directorLabel: j['directorLabel'] ?? 'توقيع وختم المدير',
        teacherLabel: j['teacherLabel'] ?? 'توقيع المعلم',
        logoBase64: j['logoBase64'] ?? '',
        showFrench: j['showFrench'] ?? true,
        showDecisionBoxes: j['showDecisionBoxes'] ?? true,
        footerNote: j['footerNote'] ?? '',
      );
}

class SchoolData {
  int version;
  SchoolInfo info;
  List<Subject> subjects;
  List<MentionScale> mentionScales;
  List<Level> levels;
  List<SchoolClass> classes;
  List<Student> students;
  List<OrientationProfile> orientations;

  /// grades[studentId][subjectId][term] = TermGrade
  Map<String, Map<String, Map<int, TermGrade>>> grades;

  SchoolData({
    this.version = 1,
    SchoolInfo? info,
    List<Subject>? subjects,
    List<MentionScale>? mentionScales,
    List<Level>? levels,
    List<SchoolClass>? classes,
    List<Student>? students,
    List<OrientationProfile>? orientations,
    Map<String, Map<String, Map<int, TermGrade>>>? grades,
  })  : info = info ?? SchoolInfo(),
        subjects = subjects ?? [],
        mentionScales = mentionScales ?? [],
        levels = levels ?? [],
        classes = classes ?? [],
        students = students ?? [],
        orientations = orientations ?? [],
        grades = grades ?? {};

  // ---------- أدوات البحث ----------
  Subject? subject(String id) => subjects.where((s) => s.id == id).firstOrNull;
  Subject? subjectByCode(String code) =>
      subjects.where((s) => s.code.toLowerCase() == code.toLowerCase()).firstOrNull;
  Level? level(String id) => levels.where((s) => s.id == id).firstOrNull;
  Level? levelByName(String name) => levels.where((s) => s.name == name).firstOrNull;
  SchoolClass? klass(String id) => classes.where((s) => s.id == id).firstOrNull;
  SchoolClass? classByName(String name) =>
      classes.where((s) => s.name.trim().toLowerCase() == name.trim().toLowerCase()).firstOrNull;
  Student? student(String id) => students.where((s) => s.id == id).firstOrNull;
  MentionScale? mentionScale(String id) => mentionScales.where((s) => s.id == id).firstOrNull;

  List<Student> studentsOf(String classId) =>
      students.where((s) => s.classId == classId).toList()..sort((a, b) => a.number.compareTo(b.number));

  List<SchoolClass> get sortedClasses {
    final l = [...classes];
    l.sort((a, b) {
      final la = levels.indexWhere((x) => x.id == a.levelId);
      final lb = levels.indexWhere((x) => x.id == b.levelId);
      if (la != lb) return la.compareTo(lb);
      return a.name.compareTo(b.name);
    });
    return l;
  }

  /// يحاول تحديد المستوى من اسم القسم (مثلا 1AS2 -> 1AS)
  Level? guessLevel(String className) {
    Level? best;
    for (final l in levels) {
      if (className.toLowerCase().startsWith(l.name.toLowerCase()) &&
          (best == null || l.name.length > best.name.length)) {
        best = l;
      }
    }
    return best;
  }

  TermGrade? grade(String studentId, String subjectId, int term) => grades[studentId]?[subjectId]?[term];

  TermGrade gradeOrCreate(String studentId, String subjectId, int term) {
    return grades
        .putIfAbsent(studentId, () => {})
        .putIfAbsent(subjectId, () => {})
        .putIfAbsent(term, () => TermGrade());
  }

  void cleanupGrades() {
    grades.removeWhere((sid, m) {
      m.removeWhere((subId, t) {
        t.removeWhere((term, g) => g.isEmpty);
        return t.isEmpty;
      });
      return m.isEmpty;
    });
  }

  Map<String, dynamic> toJson() {
    cleanupGrades();
    return {
      'app': 'seidi',
      'version': version,
      'info': info.toJson(),
      'subjects': subjects.map((e) => e.toJson()).toList(),
      'mentionScales': mentionScales.map((e) => e.toJson()).toList(),
      'levels': levels.map((e) => e.toJson()).toList(),
      'classes': classes.map((e) => e.toJson()).toList(),
      'students': students.map((e) => e.toJson()).toList(),
      'orientations': orientations.map((e) => e.toJson()).toList(),
      'grades': grades.map((sid, m) => MapEntry(
          sid, m.map((subId, t) => MapEntry(subId, t.map((term, g) => MapEntry(term.toString(), g.toJson())))))),
    };
  }

  factory SchoolData.fromJson(Map<String, dynamic> j) {
    final g = <String, Map<String, Map<int, TermGrade>>>{};
    final gj = (j['grades'] as Map?) ?? {};
    gj.forEach((sid, m) {
      final mm = <String, Map<int, TermGrade>>{};
      (m as Map).forEach((subId, t) {
        final tt = <int, TermGrade>{};
        (t as Map).forEach((term, gr) {
          tt[int.parse(term.toString())] = TermGrade.fromJson(Map<String, dynamic>.from(gr));
        });
        mm[subId.toString()] = tt;
      });
      g[sid.toString()] = mm;
    });
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        ((j[k] as List?) ?? []).map((e) => f(Map<String, dynamic>.from(e))).toList();
    return SchoolData(
      version: (j['version'] as num?)?.toInt() ?? 1,
      info: SchoolInfo.fromJson(Map<String, dynamic>.from(j['info'] ?? {})),
      subjects: list('subjects', Subject.fromJson),
      mentionScales: list('mentionScales', MentionScale.fromJson),
      levels: list('levels', Level.fromJson),
      classes: list('classes', SchoolClass.fromJson),
      students: list('students', Student.fromJson),
      orientations: list('orientations', OrientationProfile.fromJson),
      grades: g,
    );
  }
}
