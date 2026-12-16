// محرك الحساب: معدلات المواد، المعدل العام، الرتبة، التقدير، القرار

import 'models.dart';

enum Status { none, pass, cond, fail }

class SubjectResult {
  final LevelSubject ls;
  final Subject subject;
  final String name;
  final List<double?> devs; // اختبارات الفصل المعروض (أو كل الفصول في التراكمي)
  final double? devAvg; // على سلم الدرجة القصوى
  final List<double?> comps; // امتحانات الفصول 1..T
  final double? avg; // معدل المادة على سلم الدرجة القصوى
  final double? avg20; // معدل المادة على 20
  final String remark;
  SubjectResult({
    required this.ls,
    required this.subject,
    required this.name,
    required this.devs,
    required this.devAvg,
    required this.comps,
    required this.avg,
    required this.avg20,
    required this.remark,
  });

  double get coef => ls.coef;
  double get maxMark => ls.maxMark;
  double? get comp => comps.isEmpty ? null : comps.last; // امتحان الفصل الحالي
  double? get total => avg20 == null ? null : avg20! * coef; // للنظام بالضوارب
}

class StudentResult {
  final Student student;
  final SchoolClass klass;
  final Level level;
  final int term;
  final List<SubjectResult> subjects;
  final double? termAverage; // معدل الفصل (على 20)
  final List<double?> termAverages; // معدلات الفصول 1..T
  final double? annual; // المعدل السنوي (في الفصل الأخير فقط)
  final double total; // مجموع (المعدل × الضارب) أو مجموع الدرجات
  final double totalMax; // مجموع الضوارب المعتبرة أو مجموع الدرجات القصوى
  int? rank; // الرتبة الكاملة في القسم
  String decision = '';
  Status status = Status.none;
  String mention = '';

  StudentResult({
    required this.student,
    required this.klass,
    required this.level,
    required this.term,
    required this.subjects,
    required this.termAverage,
    required this.termAverages,
    required this.annual,
    required this.total,
    required this.totalMax,
  });

  /// المعدل المعتمد للترتيب والقرار
  double? get average => annual ?? termAverage;
  bool get isFinal => annual != null;

  /// هل تظهر الرتبة في الكشف حسب إعدادات المستوى
  bool get showRank {
    if (rank == null) return false;
    switch (level.rankMode) {
      case RankMode.always:
        return true;
      case RankMode.never:
        return false;
      case RankMode.minAverage:
        return (average ?? 0) >= level.rankValue - 1e-9;
      case RankMode.topN:
        return rank! <= level.rankValue;
    }
  }

  SubjectResult? bySubjectId(String id) => subjects.where((s) => s.subject.id == id).firstOrNull;
}

double? _mean(Iterable<double?> v) {
  final l = v.whereType<double>().toList();
  if (l.isEmpty) return null;
  return l.reduce((a, b) => a + b) / l.length;
}

class Engine {
  final SchoolData data;
  Engine(this.data);

  int get termCount => data.info.termCount;

  /// معدل مادة في الفصل t (على سلم الدرجة القصوى) مع تفاصيله
  SubjectResult subjectResult(Student st, Level lv, LevelSubject ls, int t) {
    final subj = data.subject(ls.subjectId)!;
    final g = data.grades[st.id]?[ls.subjectId] ?? {};
    final comps = <double?>[for (var k = 1; k <= t; k++) g[k]?.comp];
    List<double?> devsShown;
    double? devAvg;
    double? avg;
    final remark = g[t]?.remark ?? '';
    if (lv.mode == CalcMode.cumulative) {
      // كل اختبارات الفصول 1..t
      devsShown = [];
      for (var k = 1; k <= t; k++) {
        final tg = g[k];
        for (var i = 0; i < lv.devoirsPerTerm; i++) {
          devsShown.add(tg?.dev(i));
        }
      }
      devAvg = lv.devoirsPerTerm > 0 ? _mean(devsShown) : null;
      double sw = 0, sv = 0;
      for (var k = 1; k <= t; k++) {
        final c = comps[k - 1];
        if (c != null) {
          final w = lv.compWeight(k);
          sw += w;
          sv += w * c;
        }
      }
      if (devAvg != null && lv.devWeight > 0) {
        sw += lv.devWeight;
        sv += lv.devWeight * devAvg;
      }
      avg = sw > 0 ? sv / sw : null;
    } else {
      final tg = g[t];
      devsShown = [for (var i = 0; i < lv.devoirsPerTerm; i++) tg?.dev(i)];
      devAvg = lv.devoirsPerTerm > 0 ? _mean(devsShown) : null;
      final c = tg?.comp;
      double sw = 0, sv = 0;
      if (c != null) {
        sw += lv.compWeightIndep;
        sv += lv.compWeightIndep * c;
      }
      if (devAvg != null && lv.devWeight > 0) {
        sw += lv.devWeight;
        sv += lv.devWeight * devAvg;
      }
      avg = sw > 0 ? sv / sw : null;
    }
    final max = ls.maxMark <= 0 ? 20 : ls.maxMark;
    return SubjectResult(
      ls: ls,
      subject: subj,
      name: (ls.altNameAr?.isNotEmpty ?? false) ? ls.altNameAr! : subj.nameAr,
      devs: devsShown,
      devAvg: devAvg,
      comps: comps,
      avg: avg,
      avg20: avg == null ? null : avg * 20 / max,
      remark: remark,
    );
  }

  ({double? avg, double total, double totalMax}) _overall(Level lv, List<SubjectResult> subs) {
    double sc = 0, st = 0, raw = 0, rawMax = 0;
    for (final s in subs) {
      if (s.avg20 == null) continue;
      final c = lv.scheme == Scheme.points ? s.maxMark : s.coef;
      if (c <= 0) continue;
      sc += c;
      st += c * s.avg20!;
      raw += s.avg!;
      rawMax += s.maxMark;
    }
    final avg = sc > 0 ? st / sc : null;
    if (lv.scheme == Scheme.points) return (avg: avg, total: raw, totalMax: rawMax);
    return (avg: avg, total: st, totalMax: sc);
  }

  List<LevelSubject> _validSubjects(Level lv) =>
      lv.subjects.where((ls) => data.subject(ls.subjectId) != null).toList();

  StudentResult studentResult(Student st, int t) {
    final k = data.klass(st.classId)!;
    final lv = data.level(k.levelId)!;
    final lss = _validSubjects(lv);
    final subs = [for (final ls in lss) subjectResult(st, lv, ls, t)];
    final o = _overall(lv, subs);
    // معدلات الفصول السابقة
    final termAvgs = <double?>[];
    for (var x = 1; x <= t; x++) {
      if (x == t) {
        termAvgs.add(o.avg);
      } else {
        final sx = [for (final ls in lss) subjectResult(st, lv, ls, x)];
        termAvgs.add(_overall(lv, sx).avg);
      }
    }
    double? annual;
    if (t >= termCount) {
      if (lv.mode == CalcMode.cumulative) {
        annual = o.avg;
      } else {
        double sw = 0, sv = 0;
        for (var x = 1; x <= t; x++) {
          final a = termAvgs[x - 1];
          if (a != null) {
            sw += lv.termWeight(x);
            sv += lv.termWeight(x) * a;
          }
        }
        annual = sw > 0 ? sv / sw : null;
      }
    }
    return StudentResult(
      student: st,
      klass: k,
      level: lv,
      term: t,
      subjects: subs,
      termAverage: o.avg,
      termAverages: termAvgs,
      annual: annual,
      total: o.total,
      totalMax: o.totalMax,
    );
  }

  /// نتائج قسم كامل مع الرتب والقرارات والتقديرات، مرتبة حسب رقم النداء
  List<StudentResult> classResults(String classId, int t) {
    final list = [for (final st in data.studentsOf(classId)) studentResult(st, t)];
    for (final r in list) {
      final a = r.average;
      if (a != null) {
        r.rank = 1 + list.where((o) => o.average != null && o.average! > a + 1e-9).length;
      }
      final lv = r.level;
      if (r.student.decisionOverride.isNotEmpty) {
        r.decision = r.student.decisionOverride;
        r.status = Status.fail;
        if (r.decision == lv.passLabel) r.status = Status.pass;
        if (r.decision == lv.condLabel) r.status = Status.cond;
      } else if (a == null) {
        r.decision = '';
        r.status = Status.none;
      } else if (a >= lv.passMark - 1e-9) {
        r.decision = lv.passLabel;
        r.status = Status.pass;
      } else if (lv.condMark != null && a >= lv.condMark! - 1e-9) {
        r.decision = lv.condLabel;
        r.status = Status.cond;
      } else {
        r.decision = lv.failLabel;
        r.status = Status.fail;
      }
      r.mention = data.mentionScale(lv.mentionScaleId)?.labelFor(a) ?? '';
    }
    return list;
  }

  /// معدل التوجيه حسب ملف توجيه (على المعدلات السنوية للمواد)
  double? orientationAverage(StudentResult r, OrientationProfile p) {
    double sw = 0, sv = 0;
    for (final e in p.weights.entries) {
      final subj = data.subjectByCode(e.key);
      if (subj == null || e.value <= 0) continue;
      final s = r.bySubjectId(subj.id);
      if (s?.avg20 == null) continue;
      sw += e.value;
      sv += e.value * s!.avg20!;
    }
    return sw > 0 ? sv / sw : null;
  }
}

String fmt(double? v, [int digits = 2]) {
  if (v == null) return '';
  return v.toStringAsFixed(digits);
}

/// تنسيق الدرجة: بدون فواصل زائدة (14 بدلا من 14.00) ما لم تكن كسرية
String fmtMark(double? v) {
  if (v == null) return '';
  if ((v - v.roundToDouble()).abs() < 1e-9) return v.round().toString();
  return v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');
}

double? parseMark(String s) {
  final t = s.trim().replaceAll(',', '.').replaceAll('٫', '.');
  if (t.isEmpty) return null;
  // دعم الأرقام العربية الهندية
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in t.split('')) {
    final i = ar.indexOf(ch);
    b.write(i >= 0 ? i.toString() : ch);
  }
  return double.tryParse(b.toString());
}
