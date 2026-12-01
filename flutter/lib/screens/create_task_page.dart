import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../data/task_store.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// Create a task, or edit one when [task] is given.
class CreateTaskPage extends StatefulWidget {
  final Task? task;
  final DateTime? initialDate;
  final int? initialProjectId;
  const CreateTaskPage({super.key, this.task, this.initialDate, this.initialProjectId});
  @override
  State<CreateTaskPage> createState() => _CreateTaskPageState();
}

class _CreateTaskPageState extends State<CreateTaskPage> {
  late final title = TextEditingController(text: widget.task?.title ?? '');
  late final desc = TextEditingController(text: widget.task?.desc ?? '');
  late String prio = widget.task?.priority ?? 'Medium';
  late String cat = widget.task?.category ?? 'Design';
  late int? projectId = widget.task != null ? widget.task!.projectId : widget.initialProjectId;
  late int? assigneeId = widget.task != null ? widget.task!.assigneeId : store.me?.id;
  late DateTime start = widget.task?.startDate ?? widget.initialDate ?? DateTime.now();
  late DateTime due = widget.task?.dueDate ?? widget.initialDate ?? DateTime.now().add(const Duration(days: 7));
  bool saving = false;

  bool get editing => widget.task != null;

  @override
  void initState() {
    super.initState();
    if (projectId != null) store.loadMembers(projectId!);
  }

  String get assigneeName {
    if (assigneeId == null) return tr('form.unassigned');
    if (assigneeId == store.me?.id) return tr('form.me');
    for (final m in store.members[projectId] ?? const <Member>[]) {
      if (m.id == assigneeId) return m.name;
    }
    return widget.task?.assigneeName ?? tr('form.unassigned');
  }

  @override
  void dispose() {
    title.dispose();
    desc.dispose();
    super.dispose();
  }

  Future<void> pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? start : due,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => isStart ? start = picked : due = picked);
  }

  void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> save() async {
    if (title.text.trim().isEmpty) {
      say(tr('form.enterTitle'));
      return;
    }
    if (DateTime(due.year, due.month, due.day).isBefore(DateTime(start.year, start.month, start.day))) {
      say(tr('form.dateOrder'));
      return;
    }
    setState(() => saving = true);
    bool ok;
    if (editing) {
      final t = widget.task!;
      t.title = title.text.trim();
      t.desc = desc.text;
      t.priority = prio;
      t.category = cat;
      t.projectId = projectId;
      t.assigneeId = assigneeId;
      t.startDate = start;
      t.dueDate = due;
      ok = await store.update(t);
    } else {
      ok = await store.add(Task(title: title.text.trim(), desc: desc.text, priority: prio, category: cat, projectId: projectId, assigneeId: assigneeId, startDate: start, dueDate: due));
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      say(store.error ?? tr('form.saveFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final projectName = store.projectById(projectId)?.name ?? tr('form.noProject');
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: txt(t, s: 11, w: FontWeight.w600));
    Widget field(TextEditingController c, {int lines = 1}) => TextField(controller: c, maxLines: lines, style: const TextStyle(fontSize: 12), decoration: InputDecoration(filled: true, fillColor: kSoft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)));
    Widget date(DateTime d, bool isStart) => Expanded(
          child: InkWell(
            onTap: () => pickDate(isStart),
            child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)), child: Row(children: [const Icon(Icons.calendar_today_outlined, size: 14, color: kGrey), const SizedBox(width: 8), txt(fmtDate(d), s: 11)])),
          ),
        );
    Widget picker(IconData ic, String value, VoidCallback f) => InkWell(
          onTap: f,
          child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)), child: Row(children: [Icon(ic, size: 16, color: kGrey), const SizedBox(width: 8), Expanded(child: txt(value, s: 12)), const Icon(Icons.keyboard_arrow_down, color: kGrey)])),
        );
    return Scaffold(
      body: Bg(
        child: Column(children: [
          header(context, editing ? tr('form.edit') : tr('form.create')),
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: Align(alignment: AlignmentDirectional.centerStart, child: txt(tr('form.subtitle'), s: 11, c: kGrey))),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                label(tr('form.title')), field(title),
                label(tr('form.desc')), field(desc, lines: 3),
                label(tr('form.start')),
                Row(children: [date(start, true)]),
                label(tr('form.deadline')),
                Row(children: [date(due, false)]),
                label(tr('form.priority')),
                Row(children: [
                  for (final p in ['Low', 'Medium', 'High'])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: InkWell(
                          onTap: () => setState(() => prio = p),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(color: prio == p ? prioColor(p).withValues(alpha: .14) : kSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: prio == p ? prioColor(p) : Colors.transparent)),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.circle, size: 7, color: prioColor(p)), const SizedBox(width: 6), txt(trPrio(p), s: 11, c: prioColor(p))]),
                          ),
                        ),
                      ),
                    ),
                ]),
                label(tr('form.category')),
                picker(Icons.label_outline, trCat(cat), () => chooseOption(context, (v) => setState(() => cat = v))),
                label(tr('form.project')),
                picker(Icons.folder_outlined, projectName, () => chooseProject(context, store.projects, (id) => setState(() {
                  projectId = id;
                  assigneeId = store.me?.id; // default: me
                  if (id != null) store.loadMembers(id);
                }))),
                if (projectId != null) ...[
                  label(tr('form.assignee')),
                  picker(Icons.person_outline, assigneeName, () => chooseAssignee(context, store.members[projectId] ?? const <Member>[], (id) => setState(() => assigneeId = id))),
                ],
              ])),
              const SizedBox(height: 14),
              bigBtn(saving ? tr('saving') : (editing ? tr('form.saveChanges') : tr('form.saveTask')), saving ? () {} : save, icon: Icons.check),
              const SizedBox(height: 10),
              bigBtn(tr('cancel'), () => Navigator.pop(context), bg: Colors.white, fg: kText),
            ]),
          ),
        ]),
      ),
    );
  }
}
