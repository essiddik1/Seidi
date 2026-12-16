// توليد كل الكشوف والتقارير بصيغة PDF (للطباعة أو الحفظ أو المشاركة)

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'engine.dart';
import 'models.dart';

enum ReportKind {
  bulletins('كشوف الدرجات (Bulletins)', 'كشف درجات لكل تلميذ'),
  classList('لائحة القسم', 'لائحة التلاميذ مع خانات الغياب والسلوك والملاحظات'),
  ranking('ترتيب التلاميذ حسب المعدل', 'المعدل، الرتبة، التقدير والقرار لكل قسم'),
  resultsNoDecision('لائحة النتائج بدون قرار', 'المعدل والرتبة والتقدير فقط'),
  topN('الأوائل من كل قسم', 'لائحة الأوائل (العدد قابل للتحديد)'),
  failing('لائحة الراسبين من كل قسم', 'التلاميذ الذين لم يبلغوا معدل النجاح'),
  below('التلاميذ تحت معدل معين', 'التلاميذ الذين معدلهم أقل من حد تختاره'),
  detailed('النتائج المفصلة حسب المواد', 'معدلات كل المواد + المجموع والمعدل والرتبة (الامتحانات التجريبية)'),
  compositions('نتائج امتحانات القسم', 'درجات الامتحانات في كل المواد'),
  subjectSheet('كشف نتائج المادة (للأستاذ)', 'الاختبارات والامتحانات ومعدل المادة لكل تلميذ'),
  blankSheet('استمارة رصد الدرجات (فارغة)', 'استمارة ورقية فارغة يملؤها الأستاذ'),
  analysis('تحليل أسباب الرسوب', 'مواطن الضعف للتلاميذ الراسبين'),
  stats('الإحصائيات ونسب النجاح', 'نسبة النجاح لكل قسم مع التوزيع حسب الجنس'),
  orientation('التوجيه', 'معدلات التوجيه حسب الشعب');

  final String title;
  final String desc;
  const ReportKind(this.title, this.desc);
}

class ReportOptions {
  List<String> classIds;
  int term;
  List<String> subjectIds;
  String gender; // '' كل التلاميذ، M ذكور، F إناث
  int topN;
  double threshold;
  bool landscape;
  List<String>? studentIds; // لطباعة كشوف تلاميذ محددين
  ReportOptions({
    required this.classIds,
    required this.term,
    this.subjectIds = const [],
    this.gender = '',
    this.topN = 5,
    this.threshold = 10,
    this.landscape = false,
    this.studentIds,
  });
}

class PdfReports {
  static pw.Font? _reg, _bold;

  final SchoolData data;
  final Engine engine;
  PdfReports(this.data) : engine = Engine(data);

  SchoolInfo get info => data.info;

  static Future<void> loadFonts() async {
    if (_reg != null) return;
    _reg = pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
    _bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Bold.ttf'));
  }

  pw.ThemeData get _theme => pw.ThemeData.withFont(base: _reg!, bold: _bold!);

  pw.PageTheme _pageTheme({bool landscape = false, double margin = 24}) => pw.PageTheme(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: _theme,
        margin: pw.EdgeInsets.all(margin),
      );

  // ======================= أدوات مشتركة =======================

  pw.Widget _t(String s,
      {double fs = 10, bool bold = false, pw.TextAlign align = pw.TextAlign.center, PdfColor? color}) {
    return pw.Text(s,
        textDirection: pw.TextDirection.rtl,
        textAlign: align,
        style: pw.TextStyle(fontSize: fs, fontWeight: bold ? pw.FontWeight.bold : null, color: color));
  }

  pw.ImageProvider? get _logo {
    if (info.logoBase64.isEmpty) return null;
    try {
      return pw.MemoryImage(base64Decode(info.logoBase64));
    } catch (_) {
      return null;
    }
  }

  /// ترويسة الوثيقة: العربية يمينا، الشعار في الوسط، الفرنسية يسارا
  pw.Widget header({bool compact = false}) {
    final fs = compact ? 9.0 : 10.5;
    final logo = _logo;
    final ar = [info.headerAr, if (info.nameAr.isNotEmpty) info.nameAr].where((e) => e.trim().isNotEmpty).join('\n');
    final fr = [info.headerFr, if (info.nameFr.isNotEmpty) info.nameFr].where((e) => e.trim().isNotEmpty).join('\n');
    return pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(flex: 5, child: _t(ar, fs: fs, bold: true)),
      pw.Expanded(
        flex: 3,
        child: pw.Column(children: [
          if (logo != null) pw.Image(logo, height: compact ? 40 : 58, fit: pw.BoxFit.contain),
          if (info.motto.isNotEmpty) _t(info.motto, fs: fs - 1),
        ]),
      ),
      pw.Expanded(
          flex: 5,
          child: info.showFrench
              ? pw.Text(fr,
                  textDirection: pw.TextDirection.ltr,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: fs - 0.5, fontWeight: pw.FontWeight.bold))
              : pw.SizedBox()),
    ]);
  }

  pw.Widget _cell(String s,
      {double fs = 10, bool bold = false, PdfColor? bg, pw.TextAlign align = pw.TextAlign.center, double pad = 2}) {
    return pw.Container(
      color: bg,
      padding: pw.EdgeInsets.symmetric(horizontal: 2, vertical: pad),
      alignment: align == pw.TextAlign.right
          ? pw.Alignment.centerRight
          : (align == pw.TextAlign.left ? pw.Alignment.centerLeft : pw.Alignment.center),
      child: _t(s, fs: fs, bold: bold, align: align),
    );
  }

  static const _headBg = PdfColor.fromInt(0xFFE8EEF5);
  static const _weak = PdfColor.fromInt(0xFFFFE0E0);

  /// جدول بأعمدة مرتبة من اليمين لليسار
  pw.Table _table({
    List<String>? headers,
    required List<List<String>> rows,
    required List<double> flex,
    double fs = 10,
    double headFs = 10,
    Set<int> boldCols = const {},
    Set<int> rightCols = const {},
    PdfColor? Function(int row, int col)? cellColor,
    PdfColor? Function(int row)? rowColor,
    double pad = 2,
  }) {
    final n = flex.length;
    final widths = <int, pw.TableColumnWidth>{};
    for (var i = 0; i < n; i++) {
      widths[n - 1 - i] = pw.FlexColumnWidth(flex[i]);
    }
    final trs = <pw.TableRow>[];
    if (headers != null) {
      trs.add(pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          decoration: const pw.BoxDecoration(color: _headBg),
          children: [for (var i = n - 1; i >= 0; i--) _cell(headers[i], fs: headFs, bold: true, pad: pad)]));
    }
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      final rc = rowColor?.call(r);
      trs.add(pw.TableRow(
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          decoration: rc == null ? null : pw.BoxDecoration(color: rc),
          children: [
        for (var i = n - 1; i >= 0; i--)
          _cell(i < row.length ? row[i] : '',
              fs: fs,
              bold: boldCols.contains(i),
              bg: cellColor?.call(r, i),
              align: rightCols.contains(i) ? pw.TextAlign.right : pw.TextAlign.center,
              pad: pad)
      ]));
    }
    return pw.Table(
      border: pw.TableBorder.all(width: 0.6, color: PdfColors.grey700),
      columnWidths: widths,
      children: trs,
    );
  }

  /// صفحات متعددة لجدول طويل مع تكرار رأس الجدول في كل صفحة
  pw.MultiPage _listPages({
    required String title,
    String? subtitle,
    required List<String> headers,
    required List<List<String>> rows,
    required List<double> flex,
    bool landscape = false,
    double fs = 10.5,
    Set<int> boldCols = const {},
    Set<int> rightCols = const {},
    PdfColor? Function(int row, int col)? cellColor,
    PdfColor? Function(int row)? rowColor,
    List<pw.Widget> after = const [],
    double pad = 2.5,
  }) {
    return pw.MultiPage(
      pageTheme: _pageTheme(landscape: landscape, margin: 22),
      maxPages: 400,
      header: (ctx) => pw.Column(children: [
        if (ctx.pageNumber == 1) header(compact: true),
        pw.SizedBox(height: 4),
        _t(title, fs: 14, bold: true),
        if (subtitle != null && subtitle.isNotEmpty) _t(subtitle, fs: 11),
        pw.SizedBox(height: 4),
        _table(headers: headers, rows: const [], flex: flex, headFs: fs, pad: pad),
      ]),
      footer: (ctx) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        _t('${info.nameAr} — ${info.schoolYear}', fs: 8, color: PdfColors.grey700),
        _t('الصفحة ${ctx.pageNumber} من ${ctx.pagesCount}', fs: 8, color: PdfColors.grey700),
      ]),
      build: (ctx) => [
        _table(
            rows: rows,
            flex: flex,
            fs: fs,
            boldCols: boldCols,
            rightCols: rightCols,
            cellColor: cellColor,
            rowColor: rowColor,
            pad: pad),
        ...after,
      ],
    );
  }

  String _termTitle(int term, Level? lv) {
    final last = term >= info.termCount;
    if (last && lv != null && lv.mode == CalcMode.independent) return 'النتائج السنوية';
    return info.termName(term);
  }

  List<StudentResult> _results(String classId, int term, {String gender = ''}) {
    var l = engine.classResults(classId, term);
    if (gender.isNotEmpty) l = l.where((r) => r.student.gender == gender).toList();
    return l;
  }

  List<StudentResult> _byRank(List<StudentResult> l) {
    final x = l.where((r) => r.average != null).toList()
      ..sort((a, b) {
        final c = a.rank!.compareTo(b.rank!);
        return c != 0 ? c : a.student.number.compareTo(b.student.number);
      });
    return x;
  }

  String _genderLabel(String g) => g == 'M' ? ' (الذكور)' : (g == 'F' ? ' (الإناث)' : '');

  // ======================= التوليد =======================

  Future<Uint8List> build(ReportKind kind, ReportOptions o) async {
    await loadFonts();
    final doc = pw.Document(title: kind.title, author: 'سيدي');
    final classes = o.classIds.map((id) => data.klass(id)).whereType<SchoolClass>().toList();
    switch (kind) {
      case ReportKind.bulletins:
        for (final k in classes) {
          final rs = _results(k.id, o.term);
          final count = rs.where((x) => x.average != null).length;
          for (final r in rs) {
            if (o.studentIds != null && !o.studentIds!.contains(r.student.id)) continue;
            doc.addPage(_bulletin(r, count, o.landscape));
          }
        }
        break;
      case ReportKind.classList:
        for (final k in classes) {
          final sts = data.studentsOf(k.id).where((s) => o.gender.isEmpty || s.gender == o.gender).toList();
          doc.addPage(_listPages(
            title: 'لائحة القسم: ${k.name}${_genderLabel(o.gender)}',
            subtitle: 'السنة الدراسية: ${info.schoolYear}',
            headers: ['رقم النداء', 'الاسم الكامل', 'عنوان الوكيل', 'الغياب اليومي', 'السلوك', 'المواظبة', 'الملاحظات العامة'],
            flex: [1.1, 4, 2.4, 2.2, 1.3, 1.3, 2.6],
            rows: [for (final s in sts) ['${s.number}', s.name, s.contact, '', '', '', '']],
            rightCols: {1},
            pad: 4,
          ));
        }
        break;
      case ReportKind.ranking:
      case ReportKind.resultsNoDecision:
        final withDec = kind == ReportKind.ranking;
        for (final k in classes) {
          final rs = _byRank(_results(k.id, o.term, gender: o.gender));
          final lv = data.level(k.levelId);
          doc.addPage(_listPages(
            title: '${withDec ? 'ترتيب التلاميذ حسب المعدل' : 'النتائج'} — ${_termTitle(o.term, lv)} ${info.schoolYear}',
            subtitle: 'القسم: ${k.name}${_genderLabel(o.gender)}',
            headers: ['الرتبة', 'رقم النداء', 'الاسم الكامل', 'المعدل', 'التقدير العام', if (withDec) 'القرار'],
            flex: [1, 1.1, 4.5, 1.3, 2.4, if (withDec) 1.8],
            rows: [
              for (final r in rs)
                ['${r.rank}', '${r.student.number}', r.student.name, fmt(r.average), r.mention, if (withDec) r.decision]
            ],
            rightCols: {2},
            boldCols: {3},
            after: withDec ? const [] : [_signature(o.term)],
          ));
        }
        break;
      case ReportKind.topN:
      case ReportKind.failing:
      case ReportKind.below:
        final rows = <List<String>>[];
        final colored = <int>{};
        for (final k in classes) {
          var rs = _byRank(_results(k.id, o.term, gender: o.gender));
          if (kind == ReportKind.topN) rs = rs.where((r) => r.rank! <= o.topN).toList();
          if (kind == ReportKind.failing) rs = rs.where((r) => r.status == Status.fail).toList();
          if (kind == ReportKind.below) rs = rs.where((r) => r.average! < o.threshold).toList();
          if (rs.isEmpty) continue;
          colored.add(rows.length);
          rows.add(['', '', '', 'القسم ${k.name} — العدد: ${rs.length}', '', '', '']);
          for (final r in rs) {
            rows.add([
              k.name,
              '${r.rank}',
              '${r.student.number}',
              r.student.name,
              fmt(r.average),
              kind == ReportKind.topN ? r.mention : r.decision,
              r.student.contact,
            ]);
          }
        }
        final lvl = classes.isEmpty ? null : data.level(classes.first.levelId);
        final ttl = switch (kind) {
          ReportKind.topN => 'لائحة التلاميذ ${o.topN} الأوائل من كل قسم',
          ReportKind.failing => 'لائحة التلاميذ الراسبين من كل قسم',
          _ => 'لائحة التلاميذ الذين معدلهم أقل من ${fmtMark(o.threshold)}',
        };
        doc.addPage(_listPages(
          title: '$ttl — ${_termTitle(o.term, lvl)} ${info.schoolYear}${_genderLabel(o.gender)}',
          headers: ['القسم', 'الرتبة', 'رقم النداء', 'الاسم الكامل', 'المعدل', 'الملاحظات', 'عنوان الوكيل'],
          flex: [1.2, 1, 1.1, 4.2, 1.3, 2.3, 2.3],
          rows: rows,
          rightCols: {3},
          boldCols: {4},
          rowColor: (r) => colored.contains(r) ? _headBg : null,
        ));
        break;
      case ReportKind.detailed:
        for (final k in classes) {
          final lv = data.level(k.levelId)!;
          final rs = _byRank(_results(k.id, o.term, gender: o.gender));
          final subs = lv.subjects.where((ls) => data.subject(ls.subjectId) != null).toList();
          final pts = lv.scheme == Scheme.points;
          final headers = [
            'ر',
            'رقم',
            'الاسم الكامل',
            for (final ls in subs) '${_shortName(ls)}\n${pts ? '/${fmtMark(ls.maxMark)}' : '×${fmtMark(ls.coef)}'}',
            'المجموع',
            'المعدل',
            'القرار',
          ];
          final rows = [
            for (final r in rs)
              [
                '${r.rank}',
                '${r.student.number}',
                r.student.name,
                for (final ls in subs) pts ? fmtMark(r.bySubjectId(ls.subjectId)?.avg) : fmt(r.bySubjectId(ls.subjectId)?.avg20),
                '${fmt(r.total)}/${fmtMark(r.totalMax)}',
                fmt(r.average),
                r.decision,
              ]
          ];
          doc.addPage(_listPages(
            title: 'النتائج المفصلة — ${_termTitle(o.term, lv)} ${info.schoolYear}',
            subtitle: 'القسم: ${k.name}${_genderLabel(o.gender)}',
            headers: headers,
            flex: [0.7, 0.8, 3.6, for (final _ in subs) 1.1, 1.8, 1.1, 1.5],
            rows: rows,
            landscape: true,
            fs: subs.length > 12 ? 8 : 9.5,
            rightCols: {2},
            boldCols: {subs.length + 4},
            cellColor: (r, c) {
              if (c < 3 || c >= 3 + subs.length) return null;
              final s = rs[r].bySubjectId(subs[c - 3].subjectId);
              return (s?.avg20 != null && s!.avg20! < 10) ? _weak : null;
            },
          ));
        }
        break;
      case ReportKind.compositions:
        for (final k in classes) {
          final lv = data.level(k.levelId)!;
          final sts = data.studentsOf(k.id);
          final subs = lv.subjects.where((ls) => data.subject(ls.subjectId) != null).toList();
          doc.addPage(_listPages(
            title: 'نتائج امتحانات القسم ${k.name} — ${info.termName(o.term)}',
            subtitle: 'السنة الدراسية: ${info.schoolYear}',
            headers: ['N°', 'الاسم الكامل', for (final ls in subs) '${_shortName(ls)}\n/${fmtMark(ls.maxMark)}'],
            flex: [0.8, 3.8, for (final _ in subs) 1.1],
            rows: [
              for (final s in sts)
                [
                  '${s.number}',
                  s.name,
                  for (final ls in subs) fmtMark(data.grade(s.id, ls.subjectId, o.term)?.comp),
                ]
            ],
            landscape: true,
            fs: subs.length > 12 ? 8 : 9.5,
            rightCols: {1},
          ));
        }
        break;
      case ReportKind.subjectSheet:
      case ReportKind.blankSheet:
        final blank = kind == ReportKind.blankSheet;
        for (final k in classes) {
          final lv = data.level(k.levelId)!;
          final subs = lv.subjects
              .where((ls) => data.subject(ls.subjectId) != null)
              .where((ls) => o.subjectIds.isEmpty || o.subjectIds.contains(ls.subjectId))
              .toList();
          for (final ls in subs) {
            doc.addPage(_subjectSheet(k, lv, ls, o.term, blank));
          }
        }
        break;
      case ReportKind.analysis:
        for (final k in classes) {
          final lv = data.level(k.levelId)!;
          final rs = _byRank(_results(k.id, o.term, gender: o.gender)).where((r) => r.status == Status.fail).toList();
          if (rs.isEmpty) continue;
          final subs = lv.subjects.where((ls) => data.subject(ls.subjectId) != null).toList();
          doc.addPage(_listPages(
            title: 'تقرير تحليلي لمواطن الضعف للتلاميذ الراسبين — ${_termTitle(o.term, lv)}',
            subtitle: 'القسم: ${k.name} — عدد الراسبين: ${rs.length}',
            headers: [
              'N°',
              'الاسم الكامل',
              for (final ls in subs) _shortName(ls),
              'المعدل',
              'عدد مواد الضعف',
              'مواطن الضعف (أقل من 10)',
            ],
            flex: [0.7, 3.2, for (final _ in subs) 1, 1.1, 1.1, 4],
            rows: [
              for (final r in rs)
                [
                  '${r.student.number}',
                  r.student.name,
                  for (final ls in subs) fmt(r.bySubjectId(ls.subjectId)?.avg20, 1),
                  fmt(r.average),
                  '${r.subjects.where((s) => s.avg20 != null && s.avg20! < 10).length}',
                  r.subjects.where((s) => s.avg20 != null && s.avg20! < 10).map((s) => _shortName(s.ls)).join('، '),
                ]
            ],
            landscape: true,
            fs: 8.5,
            rightCols: {1, subs.length + 4},
            cellColor: (r, c) {
              if (c < 2 || c >= 2 + subs.length) return null;
              final s = rs[r].bySubjectId(subs[c - 2].subjectId);
              return (s?.avg20 != null && s!.avg20! < 10) ? _weak : null;
            },
          ));
        }
        break;
      case ReportKind.stats:
        doc.addPage(_stats(classes, o.term));
        break;
      case ReportKind.orientation:
        for (final k in classes) {
          final lv = data.level(k.levelId)!;
          final profs = data.orientations.where((p) => p.levelName.isEmpty || p.levelName == lv.name).toList();
          if (profs.isEmpty) continue;
          final rs = _byRank(_results(k.id, o.term));
          doc.addPage(_listPages(
            title: 'معدلات التوجيه — ${k.name}',
            subtitle: 'السنة الدراسية: ${info.schoolYear}',
            headers: ['N°', 'الاسم الكامل', 'المعدل', for (final p in profs) p.name, 'التوجيه المقترح'],
            flex: [0.8, 4, 1.2, for (final _ in profs) 1.6, 2.2],
            rows: [
              for (final r in rs)
                () {
                  final vals = [for (final p in profs) engine.orientationAverage(r, p)];
                  var best = -1;
                  for (var i = 0; i < vals.length; i++) {
                    if (vals[i] != null && (best < 0 || vals[i]! > vals[best]!)) best = i;
                  }
                  return [
                    '${r.student.number}',
                    r.student.name,
                    fmt(r.average),
                    for (final v in vals) fmt(v),
                    best >= 0 ? profs[best].name : '',
                  ];
                }()
            ],
            landscape: profs.length > 3,
            rightCols: {1},
          ));
        }
        break;
    }
    if (doc.document.pdfPageList.pages.isEmpty) {
      doc.addPage(pw.Page(
          pageTheme: _pageTheme(),
          build: (c) => pw.Center(child: _t('لا توجد بيانات لهذا التقرير', fs: 18, bold: true))));
    }
    return doc.save();
  }

  String _shortName(LevelSubject ls) {
    final s = data.subject(ls.subjectId)!;
    return (ls.altNameAr?.isNotEmpty ?? false) ? ls.altNameAr! : s.nameAr;
  }

  pw.Widget _signature(int term) {
    final date = info.signDate(term);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
        pw.Column(children: [
          if (date.isNotEmpty || info.city.isNotEmpty) _t('${info.city} ${date.isNotEmpty ? 'بتاريخ $date' : ''}', fs: 11),
          _t(info.directorLabel, fs: 11, bold: true),
          pw.SizedBox(height: 40),
        ]),
        pw.SizedBox(width: 40),
      ]),
    );
  }

  // ======================= كشف الدرجات =======================

  pw.Page _bulletin(StudentResult r, int classCount, bool landscape) {
    final lv = r.level;
    final st = r.student;
    final pts = lv.scheme == Scheme.points;
    final t = r.term;
    final isLast = t >= info.termCount;
    final fr = info.showFrench;

    pw.Widget infoBox() {
      // التسمية العربية وتحتها الفرنسية، ثم القيمة
      pw.Widget kv(String k, String v, {String? kfr}) => pw.Row(children: [
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, mainAxisSize: pw.MainAxisSize.min, children: [
              _t(k, fs: 10.5, bold: true),
              if (fr && kfr != null) pw.Text(kfr, style: const pw.TextStyle(fontSize: 7.5), textDirection: pw.TextDirection.ltr),
            ]),
            pw.SizedBox(width: 5),
            pw.Expanded(child: _t(v, fs: 12, align: pw.TextAlign.right)),
          ]);
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8), borderRadius: pw.BorderRadius.circular(4)),
        child: pw.Column(children: [
          pw.Row(children: [
            pw.Expanded(flex: 6, child: kv('الاسم الكامل:', st.name, kfr: 'Nom complet')),
            pw.SizedBox(width: 10),
            pw.Expanded(flex: 3, child: kv('القسم:', r.klass.name, kfr: 'Classe')),
            pw.SizedBox(width: 10),
            pw.Expanded(flex: 3, child: kv('الرقم:', '${st.number}', kfr: 'N°')),
          ]),
          pw.Row(children: [
            pw.Expanded(flex: 6, child: kv('السنة الدراسية:', info.schoolYear, kfr: 'Année scolaire')),
            pw.SizedBox(width: 10),
            pw.Expanded(flex: 3, child: kv('المستوى:', lv.cycleLabel, kfr: 'Niveau')),
            pw.SizedBox(width: 10),
            pw.Expanded(flex: 3, child: kv('الرقم المدرسي:', st.matricule, kfr: 'Matricule')),
          ]),
        ]),
      );
    }

    // ----- جدول المواد -----
    final headers = <String>[];
    final flex = <double>[];
    final rows = <List<String>>[];
    final weakCells = <(int, int)>{};
    if (pts) {
      headers.addAll(['المواد', 'الدرجة', 'الدرجة القصوى', 'الملاحظات']);
      flex.addAll([4, 1.6, 1.6, 4]);
      for (var i = 0; i < r.subjects.length; i++) {
        final s = r.subjects[i];
        rows.add([s.name, fmtMark(s.avg), fmtMark(s.maxMark), s.remark]);
        if (s.avg20 != null && s.avg20! < 10) weakCells.add((i, 1));
      }
      rows.add(['المجموع', fmtMark(r.total), fmtMark(r.totalMax), '']);
    } else {
      final cum = lv.mode == CalcMode.cumulative;
      final maxDevCols = landscape ? 9 : 4;
      final allDevCols = r.subjects.isEmpty ? 0 : r.subjects.first.devs.length;
      final devCols = allDevCols <= maxDevCols ? allDevCols : lv.devoirsPerTerm;
      headers.add('المواد');
      flex.add(3.2);
      if (fr) {
        headers.add('Matières');
        flex.add(1.6);
      }
      for (var i = 0; i < devCols; i++) {
        headers.add(fr ? 'اخ ${i + 1}\nDev${i + 1}' : 'اختبار ${i + 1}');
        flex.add(0.95);
      }
      if (lv.devoirsPerTerm > 0) {
        headers.add(fr ? 'م.الاختبارات\nM. Dev.' : 'م.الاختبارات');
        flex.add(1.3);
      }
      final compCols = cum ? t : 1;
      for (var k = 1; k <= compCols; k++) {
        final kk = cum ? k : t;
        final w = cum ? lv.compWeight(kk) : lv.compWeightIndep;
        headers.add(cum ? 'الامتحان $kk ×${fmtMark(w)}${fr ? '\n$kk°Comp' : ''}' : 'الامتحان${fr ? '\nComp.' : ''}');
        flex.add(1.25);
      }
      headers.addAll([
        fr ? 'معدل المادة\nMoy. Disc' : 'معدل المادة',
        fr ? 'الضارب\nCoeff' : 'الضارب',
        fr ? 'المجموع\nTotal' : 'المجموع',
        fr ? 'ملاحظات الأساتذة\nObs. des Prof.' : 'ملاحظات الأساتذة',
      ]);
      flex.addAll([1.4, 1, 1.4, 2.4]);
      for (var i = 0; i < r.subjects.length; i++) {
        final s = r.subjects[i];
        final devs = s.devs.length > devCols ? s.devs.sublist(s.devs.length - devCols) : s.devs;
        final row = <String>[s.name];
        if (fr) row.add(s.subject.nameFr);
        for (var j = 0; j < devCols; j++) {
          row.add(j < devs.length ? fmtMark(devs[j]) : '');
        }
        if (lv.devoirsPerTerm > 0) row.add(fmt(s.devAvg));
        for (var k = 1; k <= compCols; k++) {
          row.add(fmtMark(cum ? s.comps[k - 1] : s.comps.last));
        }
        row.addAll([fmt(s.avg20), fmtMark(s.coef), fmt(s.total), s.remark]);
        final avgCol = row.length - 4;
        if (s.avg20 != null && s.avg20! < 10) weakCells.add((i, avgCol));
        rows.add(row);
      }
    }
    final n = r.subjects.length;
    final rowFs = n > 14 ? 9.5 : 11.0;

    // ----- الملخص -----
    pw.Widget summaryCell(String k, String v, {bool big = false}) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            _t(k, fs: 11, bold: true),
            _t(v, fs: big ? 13 : 12, bold: big),
          ]),
        );
    final avgLabel = r.isFinal && lv.mode == CalcMode.independent ? 'المعدل السنوي العام:' : 'المعدل العام:';
    final summary = pw.Column(children: [
      pw.Row(children: [
        pw.Expanded(
            child: summaryCell(pts ? 'المجموع:' : 'المجموع:',
                pts ? '${fmtMark(r.total)} / ${fmtMark(r.totalMax)}' : '${fmt(r.total)} / ${fmtMark(r.totalMax)}')),
        pw.Expanded(child: summaryCell(avgLabel, '${fmt(r.average)} / 20', big: true)),
        pw.Expanded(child: summaryCell('الرتبة:', r.showRank ? '${r.rank} من $classCount' : '')),
      ]),
      if (lv.mode == CalcMode.independent && t > 1)
        pw.Row(children: [
          for (var k = 1; k <= t; k++)
            pw.Expanded(child: summaryCell('معدل ${info.termName(k)}:', fmt(r.termAverages[k - 1]))),
        ]),
      pw.Row(children: [
        pw.Expanded(flex: 2, child: summaryCell('التقدير العام:', r.mention, big: true)),
        if (pts || (isLast && !info.showDecisionBoxes))
          pw.Expanded(flex: 2, child: summaryCell('القرار:', r.decision, big: true)),
      ]),
    ]);

    pw.Widget box(String ar, String fr2, bool checked) => pw.Row(children: [
          pw.Container(
            width: 12,
            height: 12,
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.9)),
            alignment: pw.Alignment.center,
            child: checked ? _t('X', fs: 10, bold: true) : null,
          ),
          pw.SizedBox(width: 6),
          _t(ar, fs: 11),
          if (fr) ...[
            pw.SizedBox(width: 6),
            pw.Text(fr2, style: const pw.TextStyle(fontSize: 9), textDirection: pw.TextDirection.ltr),
          ],
        ]);
    final excluded = st.decisionOverride.contains('مطرود') || st.decisionOverride.toLowerCase().contains('exclu');
    final decisionBoxes = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      _t('القرار   DECISION', fs: 11, bold: true),
      box('متجاوز إلى القسم الأعلى', 'Passe en classe supérieure',
          !excluded && (r.status == Status.pass || r.status == Status.cond)),
      box('مرخص له في إعادة السنة', 'Redoublement autorisé', !excluded && r.status == Status.fail),
      box('مطرود نهائيا', 'Exclusion définitive', excluded),
    ]);

    final date = info.signDate(t);
    final signs = pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      if (isLast && info.showDecisionBoxes && !pts) pw.Expanded(child: decisionBoxes) else pw.Expanded(child: pw.SizedBox()),
      if (pts) pw.Expanded(child: pw.Column(children: [_t(info.teacherLabel, fs: 11, bold: true), pw.SizedBox(height: 40)])),
      pw.Expanded(
        child: pw.Column(children: [
          _t(info.directorLabel, fs: 11, bold: true),
          pw.SizedBox(height: 38),
          if (info.city.isNotEmpty || date.isNotEmpty)
            _t('${info.city}${date.isNotEmpty ? ' بتاريخ $date' : ''}', fs: 11),
        ]),
      ),
    ]);

    final title = '${fr ? 'كشـف الدرجات   Bulletin des notes' : 'كشـف الدرجات'} — ${_termTitle(t, lv)}';

    return pw.Page(
      pageTheme: _pageTheme(landscape: landscape, margin: 22),
      build: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        header(),
        pw.SizedBox(height: 6),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          decoration: pw.BoxDecoration(color: _headBg, border: pw.Border.all(width: 0.8)),
          child: _t(title, fs: 15, bold: true),
        ),
        pw.SizedBox(height: 6),
        infoBox(),
        pw.SizedBox(height: 8),
        _table(
          headers: headers,
          rows: rows,
          flex: flex,
          fs: rowFs,
          headFs: 9.5,
          boldCols: {0},
          rightCols: {0},
          pad: n > 14 ? 1.5 : 3,
          rowColor: (row) => pts && row == rows.length - 1 ? _headBg : null,
          cellColor: (row, col) => weakCells.contains((row, col)) ? _weak : null,
        ),
        pw.SizedBox(height: 8),
        summary,
        pw.SizedBox(height: 10),
        signs,
        if (info.footerNote.isNotEmpty) ...[pw.Spacer(), _t(info.footerNote, fs: 9)],
      ]),
    );
  }

  // ======================= كشف المادة =======================

  pw.MultiPage _subjectSheet(SchoolClass k, Level lv, LevelSubject ls, int term, bool blank) {
    final s = data.subject(ls.subjectId)!;
    final cum = lv.mode == CalcMode.cumulative;
    final sts = data.studentsOf(k.id);
    final headers = <String>['ر.', 'الاسم الكامل'];
    final flex = <double>[0.8, 4.2];
    final nDev = lv.devoirsPerTerm;
    for (var i = 0; i < nDev; i++) {
      headers.add('اختبار ${i + 1}');
      flex.add(1.1);
    }
    if (blank) {
      headers.addAll(['الامتحان', 'تصحيح الدفاتر', 'الملاحظات']);
      flex.addAll([1.3, 1.4, 2.6]);
    } else {
      if (nDev > 0) {
        headers.add('م.اخ');
        flex.add(1.1);
      }
      final compCols = cum ? term : 1;
      for (var x = 1; x <= compCols; x++) {
        headers.add(cum ? 'ام. $x' : 'الامتحان');
        flex.add(1.1);
      }
      headers.addAll(['معدل', if (lv.scheme == Scheme.coef) 'ض', if (lv.scheme == Scheme.coef) 'مجموع', 'الملاحظات']);
      flex.addAll([1.2, if (lv.scheme == Scheme.coef) 0.7, if (lv.scheme == Scheme.coef) 1.2, 2.4]);
    }
    final rows = <List<String>>[];
    for (final st in sts) {
      if (blank) {
        rows.add(['${st.number}', st.name, for (var i = 0; i < nDev; i++) '', '', '', '']);
        continue;
      }
      final sr = engine.subjectResult(st, lv, ls, term);
      final tg = data.grade(st.id, ls.subjectId, term);
      rows.add([
        '${st.number}',
        st.name,
        for (var i = 0; i < nDev; i++) fmtMark(tg?.dev(i)),
        if (nDev > 0) fmt(sr.devAvg),
        if (cum) for (var x = 1; x <= term; x++) fmtMark(sr.comps[x - 1]) else fmtMark(sr.comps.last),
        lv.scheme == Scheme.points ? fmtMark(sr.avg) : fmt(sr.avg20),
        if (lv.scheme == Scheme.coef) fmtMark(ls.coef),
        if (lv.scheme == Scheme.coef) fmt(sr.total),
        sr.remark,
      ]);
    }
    final teacher = k.teacher;
    return _listPages(
      title: '${blank ? 'استمارة رصد الدرجات' : 'كشف نتائج المادة'} — ${info.termName(term)} ${info.schoolYear}',
      subtitle:
          'القسم: ${k.name}     المادة: ${_shortName(ls)} (${s.nameFr})     الدرجة القصوى: ${fmtMark(ls.maxMark)}${teacher.isNotEmpty ? '     الأستاذ: $teacher' : ''}',
      headers: headers,
      flex: flex,
      rows: rows,
      rightCols: {1},
      pad: blank ? 4.5 : 2.5,
      after: [
        pw.SizedBox(height: 16),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
          _t('توقيع الأستاذ', fs: 11, bold: true),
          _t(info.directorLabel, fs: 11, bold: true),
        ]),
      ],
    );
  }

  // ======================= الإحصائيات =======================

  pw.MultiPage _stats(List<SchoolClass> classes, int term) {
    final rows = <List<String>>[];
    int tE = 0, tP = 0, tF = 0, tPf = 0, tEf = 0, tPm = 0, tEm = 0;
    for (final k in classes) {
      final rs = _results(k.id, term).where((r) => r.average != null).toList();
      final passed = rs.where((r) => r.status == Status.pass || r.status == Status.cond).length;
      final failed = rs.where((r) => r.status == Status.fail).length;
      final f = rs.where((r) => r.student.gender == 'F').toList();
      final m = rs.where((r) => r.student.gender == 'M').toList();
      final fp = f.where((r) => r.status == Status.pass || r.status == Status.cond).length;
      final mp = m.where((r) => r.status == Status.pass || r.status == Status.cond).length;
      final avgs = rs.map((r) => r.average!).toList();
      final mean = avgs.isEmpty ? null : avgs.reduce((a, b) => a + b) / avgs.length;
      tE += rs.length;
      tP += passed;
      tF += failed;
      tEf += f.length;
      tPf += fp;
      tEm += m.length;
      tPm += mp;
      rows.add([
        k.name,
        '${data.studentsOf(k.id).length}',
        '${rs.length}',
        '$passed',
        '$failed',
        rs.isEmpty ? '' : '${fmt(100 * passed / rs.length, 1)}%',
        m.isEmpty ? '' : '$mp/${m.length}',
        f.isEmpty ? '' : '$fp/${f.length}',
        fmt(mean),
        avgs.isEmpty ? '' : fmt(avgs.reduce((a, b) => a > b ? a : b)),
        avgs.isEmpty ? '' : fmt(avgs.reduce((a, b) => a < b ? a : b)),
      ]);
    }
    rows.add([
      'المجموع',
      '${classes.fold<int>(0, (a, k) => a + data.studentsOf(k.id).length)}',
      '$tE',
      '$tP',
      '$tF',
      tE == 0 ? '' : '${fmt(100 * tP / tE, 1)}%',
      tEm == 0 ? '' : '$tPm/$tEm',
      tEf == 0 ? '' : '$tPf/$tEf',
      '',
      '',
      '',
    ]);
    return _listPages(
      title: 'إحصائيات النتائج ونسب النجاح — ${info.termName(term)} ${info.schoolYear}',
      headers: [
        'القسم',
        'المسجلون',
        'الممتحنون',
        'الناجحون',
        'الراسبون',
        'نسبة النجاح',
        'ناجحو الذكور',
        'ناجحات الإناث',
        'معدل القسم',
        'أعلى معدل',
        'أدنى معدل',
      ],
      flex: [1.4, 1.1, 1.1, 1.1, 1.1, 1.3, 1.3, 1.3, 1.2, 1.2, 1.2],
      rows: rows,
      landscape: true,
      boldCols: {0, 5},
      rowColor: (r) => r == rows.length - 1 ? _headBg : null,
      after: [_signature(term)],
    );
  }
}
