import 'package:flutter/material.dart';

import '../store.dart';
import 'common.dart';
import 'dashboard.dart';
import 'excel_screen.dart';
import 'files_screen.dart';
import 'grades_screen.dart';
import 'levels_screen.dart';
import 'reports_screen.dart';
import 'results_screen.dart';
import 'settings_screen.dart';
import 'students_screen.dart';

class _Dest {
  final IconData icon;
  final String label;
  final Widget Function() build;
  const _Dest(this.icon, this.label, this.build);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;

  late final List<_Dest> dests = [
    _Dest(Icons.dashboard_outlined, 'الرئيسية', () => DashboardScreen(onGo: (i) => setState(() => index = i))),
    _Dest(Icons.groups_outlined, 'الأقسام والتلاميذ', () => const StudentsScreen()),
    _Dest(Icons.edit_note, 'رصد الدرجات', () => const GradesScreen()),
    _Dest(Icons.leaderboard_outlined, 'النتائج', () => const ResultsScreen()),
    _Dest(Icons.print_outlined, 'الكشوف والتقارير', () => const ReportsScreen()),
    _Dest(Icons.table_view_outlined, 'Excel استيراد/تصدير', () => const ExcelScreen()),
    _Dest(Icons.menu_book_outlined, 'المواد والمستويات', () => const LevelsScreen()),
    _Dest(Icons.settings_outlined, 'إعدادات المدرسة', () => const SettingsScreen()),
    _Dest(Icons.folder_open_outlined, 'الملفات والنسخ الاحتياطي', () => const FilesScreen()),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        if (!store.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (store.currentFile == null) {
          return const Scaffold(body: FilesScreen(welcome: true));
        }
        final wide = MediaQuery.of(context).size.width >= 900;
        final body = KeyedSubtree(key: ValueKey(index), child: dests[index].build());
        final title = Row(children: [
          Text('سيدي', style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
          const SizedBox(width: 12),
          Flexible(
            child: Text('${data.info.nameAr} — ${data.info.schoolYear}',
                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
          ),
        ]);
        final termBtn = PopupMenuButton<int>(
          tooltip: 'الفصل الحالي',
          initialValue: store.term,
          onSelected: store.setTerm,
          itemBuilder: (c) => [
            for (var t = 1; t <= data.info.termCount; t++) PopupMenuItem(value: t, child: Text(data.info.termName(t)))
          ],
          child: Chip(
            avatar: const Icon(Icons.event_note, size: 18),
            label: Text(data.info.termName(store.term)),
          ),
        );
        if (wide) {
          return Scaffold(
            appBar: AppBar(title: title, actions: [termBtn, const SizedBox(width: 12)]),
            body: Row(children: [
              NavigationRail(
                selectedIndex: index,
                onDestinationSelected: (i) => setState(() => index = i),
                labelType: NavigationRailLabelType.all,
                minWidth: 92,
                destinations: [
                  for (final d in dests)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      label: SizedBox(width: 84, child: Text(d.label, textAlign: TextAlign.center, maxLines: 2)),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ]),
          );
        }
        return Scaffold(
          appBar: AppBar(title: title, actions: [termBtn]),
          drawer: Drawer(
            child: ListView(children: [
              DrawerHeader(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.school, size: 48),
                  Text('سيدي', style: Theme.of(context).textTheme.headlineSmall),
                  Text(data.info.nameAr, textAlign: TextAlign.center),
                ]),
              ),
              for (var i = 0; i < dests.length; i++)
                ListTile(
                  leading: Icon(dests[i].icon),
                  title: Text(dests[i].label),
                  selected: i == index,
                  onTap: () {
                    setState(() => index = i);
                    Navigator.pop(context);
                  },
                ),
            ]),
          ),
          body: body,
        );
      },
    );
  }
}
