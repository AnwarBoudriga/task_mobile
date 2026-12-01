import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../widgets/common.dart';
import '../utils/navigation.dart';
import '../data/task_store.dart';
import 'dashboard_page.dart';
import 'messages_page.dart';
import 'tasks_page.dart';
import 'calendar_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  @override
  Widget build(BuildContext context) {
    final pages = [const DashboardPage(), const MessagesPage(), const TasksPage(), const CalendarPage()];
    return ValueListenableBuilder<int>(
      valueListenable: currentTab,
      builder: (context, i, _) {
        Widget nav(int idx, IconData ic, String l) => InkWell(
              onTap: () {
                if (idx == 2) projectFilterId.value = null; // plain tap on Tasks = all tasks
                currentTab.value = idx;
              },
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(ic, size: 22, color: i == idx ? kPurple : kGrey),
                txt(l, s: 10, c: i == idx ? kPurple : kGrey, w: i == idx ? FontWeight.w700 : FontWeight.w400),
              ]),
            );
        return Scaffold(
          body: IndexedStack(index: i, children: pages),
          bottomNavigationBar: Container(
            height: 72,
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              nav(0, Icons.home_outlined, tr('nav.home')),
              nav(1, Icons.chat_bubble_outline, tr('nav.messages')),
              InkWell(
                onTap: () => openCreate(context),
                child: Container(width: 48, height: 48, decoration: BoxDecoration(color: kPurple, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.add, color: Colors.white)),
              ),
              nav(2, Icons.checklist, tr('nav.tasks')),
              nav(3, Icons.calendar_today_outlined, tr('nav.calendar')),
            ]),
          ),
        );
      },
    );
  }
}
