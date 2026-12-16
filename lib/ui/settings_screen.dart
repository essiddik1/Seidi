import 'dart:convert';

import 'package:flutter/material.dart';

import 'common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Widget _field(String label, String value, ValueChanged<String> on, {int lines = 1, String? hint}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextFormField(
          initialValue: value,
          maxLines: lines,
          minLines: 1,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
          onChanged: (v) {
            on(v);
            store.changed();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final i = data.info;
    while (i.termNames.length < i.termCount) {
      i.termNames.add('الفصل ${i.termNames.length + 1}');
    }
    while (i.signatureDates.length < i.termCount) {
      i.signatureDates.add('');
    }
    Widget logo = const Icon(Icons.image_outlined, size: 64, color: Colors.grey);
    if (i.logoBase64.isNotEmpty) {
      try {
        logo = Image.memory(base64Decode(i.logoBase64), height: 90);
      } catch (_) {}
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const SectionTitle('معلومات المدرسة'),
          _field('اسم المدرسة بالعربية', i.nameAr, (v) => i.nameAr = v),
          _field('اسم المدرسة بالفرنسية', i.nameFr, (v) => i.nameFr = v),
          _field('الترويسة اليمنى (بالعربية) - كل سطر في سطر', i.headerAr, (v) => i.headerAr = v, lines: 4),
          _field('الترويسة اليسرى (بالفرنسية)', i.headerFr, (v) => i.headerFr = v, lines: 4),
          _field('الشعار النصي تحت الشعار', i.motto, (v) => i.motto = v),
          _field('المدينة (تظهر قبل تاريخ التوقيع)', i.city, (v) => i.city = v, hint: 'مثال: نواكشوط'),
          _field('السنة الدراسية', i.schoolYear, (v) => i.schoolYear = v),
          Row(children: [
            Card(child: Padding(padding: const EdgeInsets.all(8), child: logo)),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.upload_file),
              label: const Text('اختيار شعار المدرسة'),
              onPressed: () async {
                final b = await pickBytes(['png', 'jpg', 'jpeg']);
                if (b == null) return;
                if (b.length > 1500000) {
                  if (context.mounted) toast(context, 'الصورة كبيرة جدا (الحد 1.5 ميغابايت)', error: true);
                  return;
                }
                i.logoBase64 = base64Encode(b);
                store.changed();
                setState(() {});
              },
            ),
            if (i.logoBase64.isNotEmpty)
              TextButton(
                  onPressed: () {
                    i.logoBase64 = '';
                    store.changed();
                    setState(() {});
                  },
                  child: const Text('حذف الشعار')),
          ]),
          const SectionTitle('الفصول الدراسية'),
          Row(children: [
            const Text('عدد الفصول: '),
            const SizedBox(width: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
              ],
              selected: {i.termCount},
              onSelectionChanged: (s) {
                i.termCount = s.first;
                if (i.currentTerm > i.termCount) i.currentTerm = i.termCount;
                store.changed();
                setState(() {});
              },
            ),
          ]),
          for (var t = 1; t <= i.termCount; t++)
            Row(children: [
              Expanded(child: _field('اسم الفصل $t', i.termNames[t - 1], (v) => i.termNames[t - 1] = v)),
              const SizedBox(width: 8),
              Expanded(
                  child: _field('تاريخ التوقيع للفصل $t', i.signatureDates[t - 1], (v) => i.signatureDates[t - 1] = v,
                      hint: 'مثال: 26-01-2026')),
            ]),
          const SectionTitle('الكشوف'),
          _field('عبارة توقيع المدير', i.directorLabel, (v) => i.directorLabel = v),
          _field('عبارة توقيع المعلم (الابتدائي)', i.teacherLabel, (v) => i.teacherLabel = v),
          _field('ملاحظة أسفل كشف الدرجات (اختياري)', i.footerNote, (v) => i.footerNote = v),
          SwitchListTile(
            title: const Text('إظهار النصوص الفرنسية في الكشوف'),
            value: i.showFrench,
            onChanged: (v) => setState(() {
              i.showFrench = v;
              store.changed();
            }),
          ),
          SwitchListTile(
            title: const Text('إظهار خانات القرار (متجاوز / يعيد / مطرود) في كشف الفصل الأخير'),
            value: i.showDecisionBoxes,
            onChanged: (v) => setState(() {
              i.showDecisionBoxes = v;
              store.changed();
            }),
          ),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}
