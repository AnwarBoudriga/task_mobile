import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../data/task_store.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'task_details_page.dart';
import 'create_task_page.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});
  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String filter = 'All', query = '';
  String? prio;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([store, projectFilterId]), builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final project = store.projectById(projectFilterId.value);
    final pid = project?.id;
    final list = store.tasks
        .where((t) =>
            (filter == 'All' || t.status == filter) &&
            t.title.toLowerCase().contains(query.toLowerCase()) &&
            (prio == null || t.priority == prio) &&
            (pid == null || t.projectId == pid))
        .toList();

    Widget activeChip(String label, VoidCallback clear) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            txt(label, s: 10, c: kPurple),
            const SizedBox(width: 4),
            InkWell(onTap: clear, child: const Icon(Icons.close, size: 12, color: kPurple)),
          ]),
        );

    return Bg(
      child: Column(children: [
        header(context, tr('tasks.title'), back: false, trailing: circleBtn(Icons.refresh, store.load)),
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: Align(alignment: AlignmentDirectional.centerStart, child: txt(tr('tasks.subtitle'), s: 11, c: kGrey))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Icon(Icons.search, size: 18, color: kGrey),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(onChanged: (v) => setState(() => query = v), decoration: InputDecoration(hintText: tr('tasks.search'), border: InputBorder.none, isDense: true, hintStyle: const TextStyle(fontSize: 12, color: kGrey)))),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => showFilterDialog(context, prio: prio, projectId: pid, onApply: (p, id) {
                setState(() => prio = p);
                projectFilterId.value = id;
              }),
              child: Container(width: 42, height: 42, decoration: BoxDecoration(color: (prio != null || pid != null) ? const Color(0xFF4B22B0) : kPurple, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.tune, color: Colors.white, size: 18)),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            for (final f in ['All', 'To do', 'In progress', 'Completed'])
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: InkWell(
                    onTap: () => setState(() => filter = f),
                    child: Container(padding: const EdgeInsets.symmetric(vertical: 8), decoration: BoxDecoration(color: filter == f ? kPurple : Colors.white, borderRadius: BorderRadius.circular(8)), child: Center(child: txt(trFilter(f), s: 10, c: filter == f ? Colors.white : kText))),
                  ),
                ),
              ),
          ]),
        ),
        if (prio != null || project != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                if (project != null) activeChip(tr('tasks.chipProject', {'n': project.name}), () => projectFilterId.value = null),
                if (prio != null) activeChip(tr('tasks.chipPriority', {'n': trPrio(prio ?? '')}), () => setState(() => prio = null)),
              ]),
            ),
          ),
        if (store.error != null) errorBanner(store.error!, store.load),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [txt(tr('tasks.all'), s: 15, w: FontWeight.w700), txt(tr('tasks.total', {'n': list.length}), s: 10, c: kGrey)])),
        Expanded(
          child: RefreshIndicator(
            onRefresh: store.load,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
              if (store.loading && store.tasks.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              if (!store.loading && list.isEmpty && store.error == null) Padding(padding: const EdgeInsets.all(24), child: Center(child: txt(tr('tasks.none'), s: 11, c: kGrey))),
              for (final t in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailsPage(task: t))),
                    child: card(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Checkbox(
                        value: t.status == 'Completed',
                        onChanged: t.canContribute ? (v) => store.setStatus(t, v! ? 'Completed' : 'To do') : null,
                        activeColor: const Color(0xFF2EA66B),
                        visualDensity: VisualDensity.compact,
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: txt(t.title, s: 13, w: FontWeight.w700)), badge(trPrio(t.priority), prioColor(t.priority))]),
                          const SizedBox(height: 4),
                          Text(t.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: kGrey)),
                          const SizedBox(height: 8),
                          Row(children: [
                            badge(trStatus(t.status), statusColor(t.status)),
                            const SizedBox(width: 8),
                            Flexible(child: Text(t.projectName == null ? t.date : '${t.date} • ${t.projectName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: kGrey))),
                            const Spacer(),
                            if (t.canManage) ...[
                            _mini(Icons.edit_outlined, kPurple, () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateTaskPage(task: t)))),
                            const SizedBox(width: 6),
                            _mini(Icons.delete_outline, const Color(0xFFE5484D), () => confirmDelete(context, () => store.remove(t))),
                            ],
                          ]),
                        ]),
                      ),
                    ])),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _mini(IconData i, Color c, VoidCallback f) => InkWell(onTap: f, child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)), child: Icon(i, size: 14, color: c)));
}
