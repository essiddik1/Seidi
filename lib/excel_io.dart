// الاستيراد والتصدير بصيغة Excel (xlsx)

import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;

import 'engine.dart';
import 'models.dart';

class ImportReport {
  int created = 0;
  int updated = 0;
  int grades = 0;
  int classesCreated = 0;
  final List<String> errors = [];
  final List<String> notes = [];

  String summary() {
    final b = StringBuffer();
    if (classesCreated > 0) b.writeln('أقسام جديدة: $classesCreated');
    if (created > 0) b.writeln('تلاميذ جدد: $created');
    if (updated > 0) b.writeln('تلاميذ محدثون: $updated');
    if (grades > 0) b.writeln('درجات مستوردة: $grades');
    for (final n in notes) {
      b.writeln(n);
    }
    if (errors.isNotEmpty) {
      b.writeln('\nأخطاء (${errors.length}):');
      for (final e in errors.take(40)) {
        b.writeln('• $e');
      }
      if (errors.length > 40) b.writeln('... و ${errors.length - 40} أخطاء أخرى');
    }
    if (b.isEmpty) b.write('لم يتم استيراد أي شيء.');
    return b.toString().trim();
  }
}

String cellStr(xl.Data? d) {
  final v = d?.value;
  if (v == null) return '';
  if (v is xl.TextCellValue) return (v.value.text ?? v.value.toString()).trim();
  if (v is xl.IntCellValue) return '${v.value}';
  if (v is xl.DoubleCellValue) {
    final x = v.value;
    if ((x - x.roundToDouble()).abs() < 1e-9) return x.round().toString();
    return x.toString();
  }
  if (v is xl.BoolCellValue) return v.value ? 'True' : 'False';
  if (v is xl.DateCellValue) {
    return '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';
  }
  if (v is xl.FormulaCellValue) return '';
  return v.toString().trim();
}

xl.CellValue? _cv(Object? v) {
  if (v == null) return null;
  if (v is int) return xl.IntCellValue(v);
  if (v is double) {
    if ((v - v.roundToDouble()).abs() < 1e-9 && v.abs() < 1e12) return xl.IntCellValue(v.round());
    return xl.DoubleCellValue(double.parse(v.toStringAsFixed(4)));
  }
  final s = v.toString();
  if (s.isEmpty) return null;
  return xl.TextCellValue(s);
}

final _headStyle = xl.CellStyle(
  bold: true,
  backgroundColorHex: xl.ExcelColor.fromHexString('#DCE6F1'),
  horizontalAlign: xl.HorizontalAlign.Center,
  verticalAlign: xl.VerticalAlign.Center,
  textWrapping: xl.TextWrapping.WrapText,
);

class ExcelIO {
  final SchoolData data;
  ExcelIO(this.data);

  // ------------------------------------------------------------ أدوات
  xl.Excel _newBook() => xl.Excel.createExcel();

  xl.Sheet _sheet(xl.Excel e, String name, {bool rtl = true}) {
    final s = e[name];
    s.isRTL = rtl;
    return s;
  }

  void _row(xl.Sheet s, List<Object?> values, {bool head = false}) {
    s.appendRow(values.map(_cv).toList());
    if (head) {
      final r = s.maxRows - 1;
      for (var c = 0; c < values.length; c++) {
        s.cell(xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r)).cellStyle = _headStyle;
      }
    }
  }

  Uint8List _finish(xl.Excel e, String firstSheet) {
    e.setDefaultSheet(firstSheet);
    if (e.tables.containsKey('Sheet1') && firstSheet != 'Sheet1') e.delete('Sheet1');
    return Uint8List.fromList(e.encode()!);
  }

  static String _safeSheet(String s, Set<String> used) {
    var n = s.replaceAll(RegExp(r'[\[\]\*\?/\\:]'), '-');
    if (n.length > 31) n = n.substring(0, 31);
    var base = n;
    var i = 2;
    while (used.contains(n)) {
      final suf = '~$i';
      n = (base.length + suf.length > 31 ? base.substring(0, 31 - suf.length) : base) + suf;
      i++;
    }
    used.add(n);
    return n;
  }

  List<List<String>> _rows(xl.Sheet s) => [for (final r in s.rows) r.map(cellStr).toList()];

  static String _norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  // ------------------------------------------------------------ تصدير كامل
  Uint8List exportFull() {
    final e = _newBook();
    var s = _sheet(e, 'info', rtl: false);
    _row(s, ['key', 'value'], head: true);
    data.info.toJson().forEach((k, v) {
      if (k == 'logoBase64') return; // الشعار يحفظ في ورقة مستقلة لطوله
      _row(s, [k, v is List ? jsonEncode(v) : '$v']);
    });
    if (data.info.logoBase64.isNotEmpty) {
      final logo = _sheet(e, 'logo', rtl: false);
      final b = data.info.logoBase64;
      for (var i = 0; i < b.length; i += 30000) {
        _row(logo, [b.substring(i, i + 30000 > b.length ? b.length : i + 30000)]);
      }
    }

    s = _sheet(e, 'subjects');
    _row(s, ['id', 'code', 'nameAr', 'nameFr'], head: true);
    for (final x in data.subjects) {
      _row(s, [x.id, x.code, x.nameAr, x.nameFr]);
    }

    s = _sheet(e, 'mention_scales');
    _row(s, ['scale_id', 'scale_name', 'min', 'label'], head: true);
    for (final m in data.mentionScales) {
      if (m.rules.isEmpty) _row(s, [m.id, m.name, null, null]);
      for (final r in m.rules) {
        _row(s, [m.id, m.name, r.min, r.label]);
      }
    }

    s = _sheet(e, 'levels');
    const lk = [
      'id', 'name', 'cycleLabel', 'scheme', 'mode', 'devoirsPerTerm', 'compWeights', 'devWeight', 'compWeightIndep',
      'termWeights', 'passMark', 'condMark', 'passLabel', 'condLabel', 'failLabel', 'mentionScaleId', 'rankMode',
      'rankValue'
    ];
    _row(s, lk, head: true);
    for (final l in data.levels) {
      final j = l.toJson();
      _row(s, [for (final k in lk) j[k] is List ? (j[k] as List).join(';') : j[k]]);
    }

    s = _sheet(e, 'level_subjects');
    _row(s, ['level_id', 'level_name', 'subject_id', 'subject_code', 'coef', 'maxMark', 'altNameAr'], head: true);
    for (final l in data.levels) {
      for (final ls in l.subjects) {
        _row(s, [l.id, l.name, ls.subjectId, data.subject(ls.subjectId)?.code, ls.coef, ls.maxMark, ls.altNameAr]);
      }
    }

    s = _sheet(e, 'classes');
    _row(s, ['id', 'name', 'level_id', 'level_name', 'teacher'], head: true);
    for (final c in data.classes) {
      _row(s, [c.id, c.name, c.levelId, data.level(c.levelId)?.name, c.teacher]);
    }

    s = _sheet(e, 'students');
    const sk = [
      'id', 'classId', 'class', 'number', 'name', 'nameFr', 'matricule', 'nni', 'birthDate', 'birthPlace', 'gender',
      'contact', 'decisionOverride'
    ];
    _row(s, sk, head: true);
    for (final st in data.students) {
      final j = st.toJson();
      j['class'] = data.klass(st.classId)?.name;
      _row(s, [for (final k in sk) j[k]]);
    }

    s = _sheet(e, 'grades');
    var maxDev = 0;
    for (final m in data.grades.values) {
      for (final t in m.values) {
        for (final g in t.values) {
          if (g.devs.length > maxDev) maxDev = g.devs.length;
        }
      }
    }
    _row(s, [
      'student_id', 'class', 'number', 'name', 'subject_id', 'subject_code', 'term', 'comp',
      for (var i = 1; i <= maxDev; i++) 'dev$i', 'remark'
    ], head: true);
    for (final st in data.students) {
      final m = data.grades[st.id];
      if (m == null) continue;
      m.forEach((subId, t) {
        t.forEach((term, g) {
          if (g.isEmpty) return;
          _row(s, [
            st.id, data.klass(st.classId)?.name, st.number, st.name, subId, data.subject(subId)?.code, term, g.comp,
            for (var i = 0; i < maxDev; i++) g.dev(i), g.remark
          ]);
        });
      });
    }

    s = _sheet(e, 'orientations');
    _row(s, ['id', 'name', 'levelName', 'weights'], head: true);
    for (final o in data.orientations) {
      _row(s, [o.id, o.name, o.levelName, o.weights.entries.map((e) => '${e.key}=${e.value}').join(';')]);
    }
    return _finish(e, 'students');
  }

  /// استيراد نسخة كاملة صدرت من البرنامج - يعيد بيانات جديدة
  static SchoolData importFull(Uint8List bytes) {
    final e = xl.Excel.decodeBytes(bytes);
    if (!e.tables.containsKey('students') || !e.tables.containsKey('levels')) {
      throw 'هذا الملف ليس نسخة كاملة من برنامج سيدي (أوراق students و levels غير موجودة)';
    }
    List<Map<String, String>> maps(String name) {
      final t = e.tables[name];
      if (t == null || t.rows.isEmpty) return [];
      final rows = [for (final r in t.rows) r.map(cellStr).toList()];
      final h = rows.first;
      return [
        for (final r in rows.skip(1))
          if (r.any((x) => x.isNotEmpty)) {for (var i = 0; i < h.length; i++) h[i]: i < r.length ? r[i] : ''}
      ];
    }

    double? d(String? s) => s == null || s.isEmpty ? null : parseMark(s);
    final dataOut = SchoolData();
    final infoJ = <String, dynamic>{};
    for (final m in maps('info')) {
      final k = m['key'] ?? '';
      final v = m['value'] ?? '';
      if (k.isEmpty) continue;
      if (v.startsWith('[')) {
        try {
          infoJ[k] = jsonDecode(v);
          continue;
        } catch (_) {}
      }
      if (v == 'true' || v == 'false') {
        infoJ[k] = v == 'true';
      } else if (int.tryParse(v) != null && (k == 'termCount' || k == 'currentTerm')) {
        infoJ[k] = int.parse(v);
      } else {
        infoJ[k] = v;
      }
    }
    final logo = e.tables['logo'];
    if (logo != null) infoJ['logoBase64'] = logo.rows.map((r) => r.isEmpty ? '' : cellStr(r.first)).join();
    dataOut.info = SchoolInfo.fromJson(infoJ);

    for (final m in maps('subjects')) {
      dataOut.subjects.add(Subject(id: m['id'], code: m['code'] ?? '', nameAr: m['nameAr'] ?? '', nameFr: m['nameFr'] ?? ''));
    }
    final scales = <String, MentionScale>{};
    for (final m in maps('mention_scales')) {
      final sc = scales.putIfAbsent(m['scale_id']!, () => MentionScale(id: m['scale_id'], name: m['scale_name'] ?? '', rules: []));
      if ((m['min'] ?? '').isNotEmpty) sc.rules.add(MentionRule(d(m['min']) ?? 0, m['label'] ?? ''));
    }
    dataOut.mentionScales.addAll(scales.values);
    for (final m in maps('levels')) {
      List<double> dl(String k) => (m[k] ?? '').split(';').where((x) => x.isNotEmpty).map((x) => d(x) ?? 0).toList();
      dataOut.levels.add(Level.fromJson({
        ...m,
        'devoirsPerTerm': int.tryParse(m['devoirsPerTerm'] ?? '') ?? 2,
        'compWeights': dl('compWeights'),
        'termWeights': dl('termWeights'),
        'devWeight': d(m['devWeight']),
        'compWeightIndep': d(m['compWeightIndep']),
        'passMark': d(m['passMark']),
        'condMark': d(m['condMark']),
        'rankValue': d(m['rankValue']),
      }));
    }
    for (final m in maps('level_subjects')) {
      final lv = dataOut.level(m['level_id'] ?? '');
      if (lv == null) continue;
      lv.subjects.add(LevelSubject(
          subjectId: m['subject_id']!,
          coef: d(m['coef']) ?? 1,
          maxMark: d(m['maxMark']) ?? 20,
          altNameAr: (m['altNameAr'] ?? '').isEmpty ? null : m['altNameAr']));
    }
    for (final m in maps('classes')) {
      dataOut.classes.add(SchoolClass(id: m['id'], name: m['name'] ?? '', levelId: m['level_id'] ?? '', teacher: m['teacher'] ?? ''));
    }
    for (final m in maps('students')) {
      dataOut.students.add(Student(
        id: m['id'],
        classId: m['classId'] ?? '',
        number: int.tryParse(m['number'] ?? '') ?? 0,
        name: m['name'] ?? '',
        nameFr: m['nameFr'] ?? '',
        matricule: m['matricule'] ?? '',
        nni: m['nni'] ?? '',
        birthDate: m['birthDate'] ?? '',
        birthPlace: m['birthPlace'] ?? '',
        gender: m['gender'] ?? '',
        contact: m['contact'] ?? '',
        decisionOverride: m['decisionOverride'] ?? '',
      ));
    }
    for (final m in maps('grades')) {
      final sid = m['student_id'] ?? '';
      final sub = m['subject_id'] ?? '';
      final term = int.tryParse(m['term'] ?? '') ?? 0;
      if (sid.isEmpty || sub.isEmpty || term <= 0) continue;
      final g = dataOut.gradeOrCreate(sid, sub, term);
      g.comp = d(m['comp']);
      g.remark = m['remark'] ?? '';
      for (var i = 1; i <= 20; i++) {
        if (!m.containsKey('dev$i')) break;
        g.setDev(i - 1, d(m['dev$i']));
      }
    }
    for (final m in maps('orientations')) {
      final w = <String, double>{};
      for (final p in (m['weights'] ?? '').split(';')) {
        final kv = p.split('=');
        if (kv.length == 2) w[kv[0]] = d(kv[1]) ?? 0;
      }
      dataOut.orientations.add(OrientationProfile(id: m['id'], name: m['name'] ?? '', levelName: m['levelName'] ?? '', weights: w));
    }
    return dataOut;
  }

  // ------------------------------------------------------------ التلاميذ
  Uint8List exportStudents(List<String> classIds) {
    final e = _newBook();
    final s = _sheet(e, 'التلاميذ');
    _row(s, [
      'القسم', 'رقم النداء', 'الاسم الكامل', 'الاسم بالفرنسية', 'الرقم المدرسي', 'NNI', 'تاريخ الميلاد', 'مكان الميلاد',
      'الجنس', 'عنوان الوكيل'
    ], head: true);
    for (final cid in classIds) {
      final k = data.klass(cid);
      if (k == null) continue;
      for (final st in data.studentsOf(cid)) {
        _row(s, [
          k.name, st.number, st.name, st.nameFr, st.matricule, st.nni, st.birthDate, st.birthPlace,
          st.gender == 'M' ? 'ذكر' : (st.gender == 'F' ? 'أنثى' : ''), st.contact
        ]);
      }
    }
    s.setColumnWidth(2, 32);
    s.setColumnWidth(9, 20);
    return _finish(e, 'التلاميذ');
  }

  static const _aliases = <String, List<String>>{
    'class': ['القسم', 'الفصل الدراسي', 'classe', 'class', 'القسم الدراسي'],
    'number': ['رقم النداء', 'الرقم', 'no_appel', 'n°', 'no', 'number', 'رقم', 'ر.', 'ر'],
    'name': ['الاسم الكامل', 'الاسم', 'nom', 'name', 'التلميذ', 'التلميذ(ة)', 'nom complet', 'n'],
    'nameFr': ['الاسم بالفرنسية', 'nom_fr', 'nom fr'],
    'matricule': ['الرقم المدرسي', 'num_nat', 'matricule'],
    'nni': ['nni', 'الرقم الوطني'],
    'birthDate': ['تاريخ الميلاد', 'date_naiss', 'date de naissance'],
    'birthPlace': ['مكان الميلاد', 'lieu_naiss', 'lieu de naissance'],
    'gender': ['الجنس', 'garcon', 'sexe', 'genre'],
    'contact': ['عنوان الوكيل', 'contact', 'الهاتف', 'الوكيل', 'رقم الهاتف'],
  };

  Map<String, int> _detect(List<String> header) {
    final m = <String, int>{};
    for (var i = 0; i < header.length; i++) {
      final h = _norm(header[i]);
      if (h.isEmpty) continue;
      for (final e in _aliases.entries) {
        if (m.containsKey(e.key)) continue;
        if (e.value.contains(h)) {
          m[e.key] = i;
          break;
        }
      }
    }
    return m;
  }

  /// استيراد التلاميذ (يدعم أيضا جدول notes المصدر من Access)
  /// defaultClassId يستعمل إذا لم يوجد عمود القسم
  ImportReport importStudents(Uint8List bytes,
      {String? defaultClassId, String? defaultLevelId, AccessGradeOptions? access}) {
    final rep = ImportReport();
    final e = xl.Excel.decodeBytes(bytes);
    for (final t in e.tables.values) {
      final rows = _rows(t);
      // البحث عن صف العناوين
      var hi = -1;
      Map<String, int> cols = {};
      for (var i = 0; i < rows.length && i < 15; i++) {
        final c = _detect(rows[i]);
        if (c.containsKey('name')) {
          hi = i;
          cols = c;
          break;
        }
      }
      if (hi < 0) continue;
      final header = rows[hi];
      if (!cols.containsKey('class') && defaultClassId == null) {
        rep.errors.add('الورقة "${t.sheetName}": لا يوجد عمود "القسم" ولم يتم اختيار قسم افتراضي');
        continue;
      }
      var autoNum = <String, int>{};
      for (var r = hi + 1; r < rows.length; r++) {
        final row = rows[r];
        String v(String k) => cols.containsKey(k) && cols[k]! < row.length ? row[cols[k]!].trim() : '';
        final name = v('name');
        if (name.isEmpty) continue;
        SchoolClass? k;
        final cname = v('class');
        if (cname.isNotEmpty) {
          k = data.classByName(cname);
          if (k == null) {
            final lv = data.guessLevel(cname) ?? data.level(defaultLevelId ?? '') ?? data.levels.firstOrNull;
            if (lv == null) {
              rep.errors.add('سطر ${r + 1}: لا يوجد أي مستوى لإنشاء القسم $cname');
              continue;
            }
            k = SchoolClass(name: cname, levelId: lv.id);
            data.classes.add(k);
            rep.classesCreated++;
          }
        } else {
          k = data.klass(defaultClassId ?? '');
        }
        if (k == null) continue;
        var num = int.tryParse(v('number').split('.').first) ?? 0;
        if (num == 0) {
          num = (autoNum[k.id] ??
                  data.studentsOf(k.id).fold<int>(0, (a, s) => s.number > a ? s.number : a)) +
              1;
        }
        autoNum[k.id] = num;
        final kid = k.id;
        var st = data.students.where((s) => s.classId == kid && s.number == num).firstOrNull ??
            data.students.where((s) => s.classId == kid && _norm(s.name) == _norm(name)).firstOrNull;
        if (st == null) {
          st = Student(classId: k.id, number: num, name: name);
          data.students.add(st);
          rep.created++;
        } else {
          st.name = name;
          st.number = num;
          rep.updated++;
        }
        void set(String key, void Function(String) f) {
          final x = v(key);
          if (x.isNotEmpty) f(x);
        }

        set('nameFr', (x) => st!.nameFr = x);
        set('matricule', (x) => st!.matricule = x);
        set('nni', (x) => st!.nni = x);
        set('birthDate', (x) => st!.birthDate = x);
        set('birthPlace', (x) => st!.birthPlace = x);
        set('contact', (x) => st!.contact = x);
        set('gender', (x) {
          final g = _norm(x);
          if (['m', 'ذكر', 'true', 'garçon', 'garcon', 'h', '1', '-1'].contains(g)) st!.gender = 'M';
          if (['f', 'أنثى', 'انثى', 'false', 'fille', '0'].contains(g)) st!.gender = 'F';
        });
        if (access != null) _importAccessGrades(st, k, header, row, access, rep, r + 1);
      }
    }
    return rep;
  }

  // أعمدة Access: math_comp1, ar_dev2, r_fr ...
  void _importAccessGrades(Student st, SchoolClass k, List<String> header, List<String> row,
      AccessGradeOptions o, ImportReport rep, int line) {
    final lv = data.level(k.levelId);
    if (lv == null) return;
    final rx = RegExp(r'^([a-z]+)_(comp|dev)(\d)$');
    final rr = RegExp(r'^r_([a-z]+)$');
    for (var i = 0; i < header.length && i < row.length; i++) {
      final h = header[i].trim().toLowerCase();
      final val = row[i].trim();
      if (val.isEmpty) continue;
      var m = rx.firstMatch(h);
      if (m != null) {
        var code = m.group(1)!;
        if (code == 'maths') code = 'math';
        final subj = data.subjectByCode(code);
        if (subj == null || !lv.subjects.any((x) => x.subjectId == subj.id)) continue;
        final idx = int.parse(m.group(3)!);
        final x = parseMark(val);
        if (x == null) continue;
        if (m.group(2) == 'comp') {
          final term = o.compByIndex ? idx : o.targetTerm;
          if (term < 1 || term > data.info.termCount) continue;
          data.gradeOrCreate(st.id, subj.id, term).comp = x;
        } else {
          final term = o.devByIndex ? idx : o.targetTerm;
          if (term < 1 || term > data.info.termCount) continue;
          final slot = o.devByIndex ? 0 : idx - 1;
          data.gradeOrCreate(st.id, subj.id, term).setDev(slot, x);
        }
        rep.grades++;
        continue;
      }
      m = rr.firstMatch(h);
      if (m != null) {
        var code = m.group(1)!;
        if (code == 'maths') code = 'math';
        final subj = data.subjectByCode(code);
        if (subj == null) continue;
        data.gradeOrCreate(st.id, subj.id, o.targetTerm).remark = val;
      }
    }
  }

  // ------------------------------------------------------------ النتائج
  Uint8List exportResults(List<String> classIds, int term) {
    final e = _newBook();
    final used = <String>{};
    final eng = Engine(data);
    String? first;
    for (final cid in classIds) {
      final k = data.klass(cid);
      if (k == null) continue;
      final lv = data.level(k.levelId)!;
      final name = _safeSheet(k.name, used);
      first ??= name;
      final s = _sheet(e, name);
      final subs = lv.subjects.where((x) => data.subject(x.subjectId) != null).toList();
      final pts = lv.scheme == Scheme.points;
      _row(s, ['${data.info.nameAr} — ${data.info.termName(term)} ${data.info.schoolYear} — القسم: ${k.name}']);
      _row(s, [
        'رقم النداء', 'الاسم الكامل',
        for (final ls in subs) '${data.subject(ls.subjectId)!.nameAr} (${pts ? '/${fmtMark(ls.maxMark)}' : '×${fmtMark(ls.coef)}'})',
        'المجموع', 'المعدل', if (term >= data.info.termCount) 'المعدل السنوي', 'الرتبة', 'التقدير', 'القرار'
      ], head: true);
      for (final r in eng.classResults(cid, term)) {
        _row(s, [
          r.student.number, r.student.name,
          for (final ls in subs)
            pts ? r.bySubjectId(ls.subjectId)?.avg : _round(r.bySubjectId(ls.subjectId)?.avg20),
          _round(r.total), _round(r.termAverage), if (term >= data.info.termCount) _round(r.annual), r.rank, r.mention,
          r.decision
        ]);
      }
      s.setColumnWidth(1, 30);
    }
    return _finish(e, first ?? 'Sheet1');
  }

  double? _round(double? v) => v == null ? null : double.parse(v.toStringAsFixed(2));

  // ------------------------------------------------------------ قالب الأساتذة
  Uint8List teacherTemplate(List<String> classIds, List<String> subjectIds, int term) {
    final e = _newBook();
    final used = <String>{'_seidi'};
    final meta = <List<Object?>>[];
    String? first;
    for (final cid in classIds) {
      final k = data.klass(cid);
      if (k == null) continue;
      final lv = data.level(k.levelId)!;
      for (final ls in lv.subjects) {
        if (subjectIds.isNotEmpty && !subjectIds.contains(ls.subjectId)) continue;
        final subj = data.subject(ls.subjectId);
        if (subj == null) continue;
        final name = _safeSheet('${k.name} ${subj.code.isEmpty ? subj.nameAr : subj.code}', used);
        first ??= name;
        meta.add([name, k.id, subj.id, term, k.name, subj.nameAr]);
        final s = _sheet(e, name);
        _row(s, ['${data.info.nameAr} — استمارة رصد الدرجات — ${data.info.termName(term)} ${data.info.schoolYear}']);
        _row(s, ['القسم:', k.name, 'المادة:', subj.nameAr, 'الدرجة القصوى:', ls.maxMark, 'الأستاذ:', k.teacher]);
        _row(s, ['يرجى ملء الدرجات فقط دون تغيير الأعمدة أو ترتيب الأسطر. الخانة الفارغة لا تغير الدرجة الموجودة.']);
        _row(s, [
          'ID', 'رقم النداء', 'الاسم الكامل',
          for (var i = 1; i <= lv.devoirsPerTerm; i++) 'اختبار $i',
          'الامتحان', 'الملاحظة'
        ], head: true);
        for (final st in data.studentsOf(k.id)) {
          final g = data.grade(st.id, subj.id, term);
          _row(s, [
            st.id, st.number, st.name,
            for (var i = 0; i < lv.devoirsPerTerm; i++) g?.dev(i),
            g?.comp, g?.remark
          ]);
        }
        s.setColumnWidth(0, 4);
        s.setColumnWidth(2, 30);
        s.setColumnWidth(3 + lv.devoirsPerTerm + 1, 25);
      }
    }
    final ms = _sheet(e, '_seidi', rtl: false);
    _row(ms, ['sheet', 'class_id', 'subject_id', 'term', 'class', 'subject'], head: true);
    for (final m in meta) {
      _row(ms, m);
    }
    return _finish(e, first ?? '_seidi');
  }

  /// استيراد قالب الأساتذة بعد ملئه
  ImportReport importTeacher(Uint8List bytes) {
    final rep = ImportReport();
    final e = xl.Excel.decodeBytes(bytes);
    final meta = e.tables['_seidi'];
    if (meta == null) {
      rep.errors.add('هذا الملف ليس قالب أساتذة صادرا من برنامج سيدي (ورقة _seidi غير موجودة)');
      return rep;
    }
    final mrows = _rows(meta);
    for (final m in mrows.skip(1)) {
      if (m.length < 4) continue;
      final sheet = e.tables[m[0]];
      final k = data.klass(m[1]);
      final subj = data.subject(m[2]);
      final term = int.tryParse(m[3]) ?? 0;
      if (sheet == null || k == null || subj == null || term < 1) {
        rep.errors.add('الورقة "${m[0]}": القسم أو المادة غير موجود في ملف البيانات الحالي');
        continue;
      }
      final lv = data.level(k.levelId)!;
      final ls = lv.subjects.where((x) => x.subjectId == subj.id).firstOrNull;
      final max = ls?.maxMark ?? 20;
      final rows = _rows(sheet);
      final hi = rows.indexWhere((r) => r.isNotEmpty && r.first.trim() == 'ID');
      if (hi < 0) {
        rep.errors.add('الورقة "${m[0]}": لم يتم العثور على صف العناوين (ID)');
        continue;
      }
      final h = rows[hi];
      final devCols = <int, int>{};
      int? compCol, remCol;
      for (var i = 0; i < h.length; i++) {
        final x = h[i].trim();
        final dm = RegExp(r'^اختبار\s*(\d+)$').firstMatch(x);
        if (dm != null) devCols[i] = int.parse(dm.group(1)!) - 1;
        if (x == 'الامتحان') compCol = i;
        if (x == 'الملاحظة') remCol = i;
      }
      var count = 0;
      for (var r = hi + 1; r < rows.length; r++) {
        final row = rows[r];
        if (row.isEmpty || row.first.trim().isEmpty) continue;
        final st = data.student(row.first.trim());
        if (st == null || st.classId != k.id) {
          rep.errors.add('${m[0]} سطر ${r + 1}: التلميذ غير موجود');
          continue;
        }
        double? read(int c) {
          if (c >= row.length) return null;
          final s = row[c].trim();
          if (s.isEmpty) return null;
          final v = parseMark(s);
          if (v == null) {
            rep.errors.add('${m[0]} - ${st.name}: قيمة غير صالحة "$s"');
            return null;
          }
          if (v < 0 || v > max) {
            rep.errors.add('${m[0]} - ${st.name}: الدرجة $s خارج المجال 0 - ${fmtMark(max)}');
            return null;
          }
          return v;
        }

        devCols.forEach((c, slot) {
          final v = read(c);
          if (v != null) {
            data.gradeOrCreate(st.id, subj.id, term).setDev(slot, v);
            count++;
          }
        });
        if (compCol != null) {
          final v = read(compCol);
          if (v != null) {
            data.gradeOrCreate(st.id, subj.id, term).comp = v;
            count++;
          }
        }
        if (remCol != null && remCol < row.length && row[remCol].trim().isNotEmpty) {
          data.gradeOrCreate(st.id, subj.id, term).remark = row[remCol].trim();
        }
      }
      rep.grades += count;
      rep.notes.add('${k.name} — ${subj.nameAr}: $count درجة');
    }
    return rep;
  }
}

class AccessGradeOptions {
  /// comp1→الفصل1، comp2→الفصل2 ... (الثانوي) وإلا كل الامتحانات للفصل المحدد (الابتدائي: comp3)
  bool compByIndex;

  /// dev1→الفصل1 ... وإلا dev1,dev2,dev3 = اختبارات 1،2،3 في الفصل المحدد
  bool devByIndex;
  int targetTerm;
  AccessGradeOptions({this.compByIndex = true, this.devByIndex = false, this.targetTerm = 1});
}
