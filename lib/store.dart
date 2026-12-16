// حفظ البيانات محليا (بدون إنترنت) في ملفات JSON داخل مجلد المستندات

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'defaults.dart';
import 'engine.dart';
import 'models.dart';

class FileEntry {
  final File file;
  final String title;
  final DateTime modified;
  FileEntry(this.file, this.title, this.modified);
}

class AppStore extends ChangeNotifier {
  static final AppStore I = AppStore._();
  AppStore._();

  late Directory dir;
  File? currentFile;
  SchoolData data = SchoolData();
  Timer? _saveTimer;
  bool loaded = false;
  String? lastError;

  Engine get engine => Engine(data);
  int get term => data.info.currentTerm;

  Future<void> init() async {
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = Directory.current;
    }
    dir = Directory('${base.path}${Platform.pathSeparator}Seidi');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final cfg = File('${dir.path}${Platform.pathSeparator}last.txt');
    if (cfg.existsSync()) {
      final p = cfg.readAsStringSync().trim();
      if (p.isNotEmpty && File(p).existsSync()) {
        try {
          await open(File(p));
        } catch (e) {
          lastError = '$e';
        }
      }
    }
    loaded = true;
    notifyListeners();
  }

  List<FileEntry> listFiles() {
    final l = <FileEntry>[];
    for (final f in dir.listSync().whereType<File>()) {
      if (!f.path.toLowerCase().endsWith('.seidi')) continue;
      String title = f.uri.pathSegments.last.replaceAll('.seidi', '');
      try {
        final j = jsonDecode(f.readAsStringSync());
        final info = j['info'] ?? {};
        title = '${info['nameAr'] ?? ''} — ${info['schoolYear'] ?? ''}';
      } catch (_) {}
      l.add(FileEntry(f, title, f.lastModifiedSync()));
    }
    l.sort((a, b) => b.modified.compareTo(a.modified));
    return l;
  }

  Future<void> open(File f) async {
    final j = jsonDecode(await f.readAsString());
    if (j is! Map || j['app'] != 'seidi') throw 'الملف ليس ملف بيانات لبرنامج سيدي';
    data = SchoolData.fromJson(Map<String, dynamic>.from(j));
    currentFile = f;
    _rememberLast();
    notifyListeners();
  }

  String _safeName(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');

  Future<void> createNew(SchoolType type, String schoolName, String year) async {
    final d = buildDefaultData(type, schoolYear: year);
    d.info.nameAr = schoolName;
    await adopt(d);
  }

  /// اعتماد بيانات جديدة في ملف جديد
  Future<void> adopt(SchoolData d) async {
    var name = _safeName('${d.info.nameAr}_${d.info.schoolYear}');
    if (name.isEmpty) name = 'seidi';
    var f = File('${dir.path}${Platform.pathSeparator}$name.seidi');
    var i = 2;
    while (f.existsSync()) {
      f = File('${dir.path}${Platform.pathSeparator}${name}_$i.seidi');
      i++;
    }
    data = d;
    currentFile = f;
    await saveNow();
    _rememberLast();
    notifyListeners();
  }

  /// استبدال بيانات الملف الحالي (استيراد نسخة كاملة)
  Future<void> replaceCurrent(SchoolData d) async {
    data = d;
    if (currentFile == null) {
      await adopt(d);
      return;
    }
    await saveNow();
    notifyListeners();
  }

  void _rememberLast() {
    if (currentFile == null) return;
    File('${dir.path}${Platform.pathSeparator}last.txt').writeAsStringSync(currentFile!.path);
  }

  void closeFile() {
    saveNow();
    currentFile = null;
    File('${dir.path}${Platform.pathSeparator}last.txt').writeAsStringSync('');
    notifyListeners();
  }

  String toJsonString() => const JsonEncoder.withIndent(' ').convert(data.toJson());

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    if (currentFile == null) return;
    try {
      final tmp = File('${currentFile!.path}.tmp');
      await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
      if (currentFile!.existsSync()) {
        // نسخة احتياطية تلقائية واحدة
        await currentFile!.copy('${currentFile!.path}.bak');
      }
      await tmp.rename(currentFile!.path);
      lastError = null;
    } catch (e) {
      lastError = 'تعذر الحفظ: $e';
    }
  }

  /// يستدعى بعد كل تعديل: إعادة رسم الواجهة + حفظ مؤجل
  void changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), saveNow);
  }

  void setTerm(int t) {
    data.info.currentTerm = t;
    changed();
  }

  /// سنة دراسية جديدة: نفس الإعدادات والتلاميذ بدون درجات
  Future<void> newYearFrom(String year, {bool keepStudents = true}) async {
    final copy = SchoolData.fromJson(jsonDecode(jsonEncode(data.toJson())));
    copy.grades.clear();
    copy.info.schoolYear = year;
    copy.info.currentTerm = 1;
    copy.info.signatureDates = List.filled(copy.info.termCount, '');
    if (!keepStudents) copy.students.clear();
    for (final s in copy.students) {
      s.decisionOverride = '';
    }
    await adopt(copy);
  }

  void deleteFile(File f) {
    if (currentFile?.path == f.path) closeFile();
    if (f.existsSync()) f.deleteSync();
  }
}
