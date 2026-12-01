import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../data/task_store.dart';
import 'create_task_page.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

class TaskDetailsPage extends StatefulWidget {
  final Task task;
  const TaskDetailsPage({super.key, required this.task});
  @override
  State<TaskDetailsPage> createState() => _TaskDetailsPageState();
}

class _TaskDetailsPageState extends State<TaskDetailsPage> {
  final newItem = TextEditingController();

  @override
  void initState() {
    super.initState();
    store.loadChecklist(widget.task); // checklist comes from the backend
  }

  @override
  void dispose() {
    newItem.dispose();
    super.dispose();
  }

  Future<void> addItem() async {
    final text = newItem.text.trim();
    if (text.isEmpty) return;
    newItem.clear();
    await store.addCheck(widget.task, text);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final t = widget.task;
    final done = t.checklist.where((i) => i.done).length;
    Widget row(IconData i, Color c, String l, String v, Color vc) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [Icon(i, size: 16, color: c), const SizedBox(width: 10), txt(l, s: 11, c: kGrey), const Spacer(), txt(v, s: 11, w: FontWeight.w600, c: vc)]));
    return Scaffold(
      body: Bg(
        child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
          header(context, tr('det.title')),
          if (store.error != null) errorBanner(store.error!, () => store.loadChecklist(t)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              badge(t.projectName ?? trCat(t.category), kPurple),
              const SizedBox(height: 10),
              txt(t.title, s: 24, w: FontWeight.w800),
              txt('${tr('det.createdBy', {'n': t.createdByName ?? tr('det.unknown')})}${t.createdAt == null ? '' : ' • ${fmtShort(t.createdAt!)}'}', s: 10, c: kGrey),
              const SizedBox(height: 14),
              card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                row(Icons.flag_outlined, kPurple, tr('det.status'), trStatus(t.status), statusColor(t.status)),
                row(Icons.outlined_flag, prioColor(t.priority), tr('form.priority'), trPrio(t.priority), prioColor(t.priority)),
                row(Icons.calendar_today_outlined, const Color(0xFF3B82F6), tr('form.deadline'), t.date, kPurple),
                row(Icons.person_outline, kGrey, tr('det.assignee'), t.assigneeName ?? tr('form.unassigned'), kText),
                row(Icons.folder_outlined, kGrey, tr('form.category'), trCat(t.category), kText),
                const SizedBox(height: 6),
                if (t.canContribute) Row(children: [
                  for (final s in ['To do', 'In progress', 'Completed'])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: InkWell(
                        onTap: () => store.setStatus(t, s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: t.status == s ? statusColor(s) : kSoft, borderRadius: BorderRadius.circular(8)),
                          child: txt(trStatus(s), s: 10, c: t.status == s ? Colors.white : kText),
                        ),
                      ),
                    ),
                ]),
              ])),
              const SizedBox(height: 12),
              card(SizedBox(width: double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(tr('det.description'), s: 12, w: FontWeight.w700), const SizedBox(height: 8), txt(t.desc.isEmpty ? tr('det.noDescription') : t.desc, s: 11, c: kGrey), const SizedBox(height: 12)]))),
              const SizedBox(height: 12),
              card(Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [txt(tr('det.checklist'), s: 12, w: FontWeight.w700), txt(tr('det.checkProgress', {'d': done, 'n': t.checklist.length}), s: 10, c: kGrey)]),
                for (final it in t.checklist)
                  Row(children: [
                    Checkbox(value: it.done, onChanged: t.canContribute ? (_) => store.toggleCheck(t, it) : null, activeColor: kPurple, visualDensity: VisualDensity.compact),
                    Expanded(child: txt(it.text, s: 11, c: it.done ? kGrey : kText)),
                    if (t.canContribute) InkWell(onTap: () => store.removeCheck(t, it), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.close, size: 16, color: kGrey))),
                  ]),
                if (t.canContribute) Row(children: [
                  Expanded(
                    child: TextField(
                      controller: newItem,
                      onSubmitted: (_) => addItem(),
                      style: const TextStyle(fontSize: 11),
                      decoration: InputDecoration(hintText: tr('det.addItem'), hintStyle: const TextStyle(fontSize: 11, color: kGrey), border: InputBorder.none, isDense: true),
                    ),
                  ),
                  IconButton(onPressed: addItem, icon: const Icon(Icons.add_circle, color: kPurple)),
                ]),
              ])),
              const SizedBox(height: 14),
              if (t.canContribute) bigBtn(t.status == 'Completed' ? tr('det.markUndone') : tr('det.markDone'), () => store.setStatus(t, t.status == 'Completed' ? 'To do' : 'Completed'), icon: Icons.check),
              const SizedBox(height: 10),
              if (t.canManage) Row(children: [
                Expanded(child: bigBtn(tr('det.edit'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => CreateTaskPage(task: t))), bg: Colors.white, fg: kText, icon: Icons.edit_outlined)),
                const SizedBox(width: 10),
                Expanded(child: bigBtn(tr('det.delete'), () => confirmDelete(context, () async { if (await store.remove(t) && mounted) Navigator.pop(context); }), bg: const Color(0xFFFBE4E4), fg: const Color(0xFFE5484D), icon: Icons.delete_outline)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
