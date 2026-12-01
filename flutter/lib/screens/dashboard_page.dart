import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../data/task_store.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'task_details_page.dart';
import 'projects_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool mine = true;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final now = DateTime.now();
    final greeting = now.hour < 12 ? tr('greet.morning') : now.hour < 18 ? tr('greet.afternoon') : tr('greet.evening');
    final shown = (mine ? store.myProjects : store.receivedProjects).take(2).toList();

    Widget stat(IconData i, Color c, String n, String l) => Expanded(
          child: card(Row(children: [
            Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)), child: Icon(i, color: c, size: 18)),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(n, s: 22, w: FontWeight.w700), txt(l, s: 10, c: kGrey)]),
          ])),
        );

    Widget project(Project p, bool filled) => InkWell(
          onTap: () => showProjectTasks(p.id),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: filled ? kPurple : Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.folder_outlined, color: filled ? Colors.white : kText, size: 20),
              const SizedBox(height: 8),
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: filled ? Colors.white : kText)),
              txt(tr('proj.counts', {'n': p.taskCount, 'd': p.doneCount}), s: 10, c: filled ? Colors.white70 : kGrey),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [txt(tr('dash.progress'), s: 10, c: filled ? Colors.white70 : kGrey), txt('${p.progress}%', s: 10, c: filled ? Colors.white : kText)]),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: p.progress / 100, minHeight: 4, backgroundColor: filled ? Colors.white24 : kSoft, color: filled ? Colors.white : kPurple),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [txt(p.dueDate == null ? tr('proj.noDue') : tr('proj.due', {'d': fmtShort(p.dueDate!)}), s: 10, c: filled ? Colors.white70 : kGrey), Icon(Icons.arrow_forward, size: 14, color: filled ? Colors.white : kText)]),
            ]),
          ),
        );

    return Bg(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          InkWell(onTap: () => showAccount(context), child: const CircleAvatar(radius: 20, backgroundColor: Color(0xFFD9CCF9), child: Icon(Icons.person, color: kPurple))),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(greeting, s: 11, c: kGrey), txt(store.me?.name ?? '...', s: 14, w: FontWeight.w700)]),
          const Spacer(),
          Stack(clipBehavior: Clip.none, children: [
            circleBtn(Icons.notifications_none, () => showNotifications(context)),
            if (store.alertCount > 0) Positioned(right: 2, top: 2, child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle))),
          ]),
        ]),
        if (store.error != null) ...[const SizedBox(height: 12), errorBanner(store.error!, store.load)],
        const SizedBox(height: 20),
        txt(tr('dash.title'), s: 22, w: FontWeight.w800),
        txt(tr('dash.subtitle'), s: 11, c: kGrey),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [badge(tr('dash.overview'), kPurple), txt(fmtLong(now), s: 10, c: kGrey)]),
        const SizedBox(height: 10),
        Row(children: [stat(Icons.grid_view, kPurple, '${store.total}', tr('dash.total')), const SizedBox(width: 10), stat(Icons.calendar_today, const Color(0xFF3B82F6), '${store.dueToday}', tr('dash.dueToday'))]),
        const SizedBox(height: 10),
        Row(children: [stat(Icons.check, const Color(0xFF2EA66B), '${store.completed}', tr('dash.completed')), const SizedBox(width: 10), stat(Icons.access_time, const Color(0xFFF59E0B), '${store.pending}', tr('dash.pending'))]),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          txt(tr('dash.projects'), s: 15, w: FontWeight.w700),
          InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProjectsPage())), child: txt(tr('dash.viewAll'), s: 11, c: kPurple)),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            for (final e in [true, false])
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => mine = e),
                  child: Container(padding: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: mine == e ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(8)), child: Center(child: txt(e ? tr('dash.myProjects') : tr('dash.received'), s: 11, w: FontWeight.w600, c: mine == e ? kPurple : kGrey))),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: txt(mine ? tr('dash.noProjects') : tr('dash.noReceived'), s: 11, c: kGrey))
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: project(shown[0], true)),
            const SizedBox(width: 10),
            Expanded(child: shown.length > 1 ? project(shown[1], false) : const SizedBox()),
          ]),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          txt(tr('dash.recent'), s: 15, w: FontWeight.w700),
          InkWell(onTap: showAllTasks, child: txt(tr('dash.seeAll'), s: 11, c: kPurple)),
        ]),
        const SizedBox(height: 10),
        if (store.loading && store.tasks.isEmpty) const Center(child: CircularProgressIndicator()),
        if (!store.loading && store.tasks.isEmpty && store.error == null) txt(tr('dash.noTasks'), s: 11, c: kGrey),
        for (final t in store.tasks.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailsPage(task: t))),
              child: card(Row(children: [
                Icon(t.status == 'Completed' ? Icons.check_box : Icons.check_box_outline_blank, color: t.status == 'Completed' ? const Color(0xFF2EA66B) : kGrey),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(t.title, s: 13, w: FontWeight.w600), txt('${t.date} • ${trStatus(t.status)}', s: 10, c: kGrey)])),
                badge(trPrio(t.priority), prioColor(t.priority)),
              ])),
            ),
          ),
      ]),
    );
  }
}
