import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../data/task_store.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

void showProjectForm(BuildContext c, {Project? project}) => popup(c, _ProjectForm(project: project));

class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    Widget mini(IconData i, Color c, VoidCallback f) => InkWell(onTap: f, child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)), child: Icon(i, size: 14, color: c)));

    Widget tile(Project p) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () {
              Navigator.pop(context);
              showProjectTasks(p.id);
            },
            child: card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.folder_outlined, color: kPurple, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  txt(p.name, s: 13, w: FontWeight.w700),
                  txt(p.isMine ? tr('proj.counts', {'n': p.taskCount, 'd': p.doneCount}) : tr('proj.countsFrom', {'n': p.taskCount, 'd': p.doneCount, 'o': p.ownerName}), s: 10, c: kGrey),
                ])),
                mini(Icons.group_outlined, kPurple, () => showMembers(context, p)),
                if (p.isMine) ...[
                  const SizedBox(width: 6),
                  mini(Icons.edit_outlined, kPurple, () => showProjectForm(context, project: p)),
                  const SizedBox(width: 6),
                  mini(Icons.delete_outline, const Color(0xFFE5484D), () => confirmDelete(context, () => store.removeProject(p), project: true)),
                ],
              ]),
              if (p.description.isNotEmpty) ...[const SizedBox(height: 8), Text(p.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: kGrey))],
              const SizedBox(height: 10),
              LinearProgressIndicator(value: p.progress / 100, minHeight: 4, backgroundColor: kSoft, color: kPurple),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [txt('${p.progress}%', s: 10, c: kText), txt(p.dueDate == null ? tr('proj.noDue') : tr('proj.due', {'d': fmtShort(p.dueDate!)}), s: 10, c: kGrey)]),
            ])),
          ),
        );

    final mine = store.myProjects;
    final received = store.receivedProjects;
    return Scaffold(
      body: Bg(
        child: Column(children: [
          header(context, tr('projects.title'), trailing: circleBtn(Icons.add, () => showProjectForm(context))),
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 6), child: Align(alignment: AlignmentDirectional.centerStart, child: txt(tr('projects.hint'), s: 11, c: kGrey))),
          if (store.error != null) errorBanner(store.error!, store.load),
          Expanded(
            child: RefreshIndicator(
              onRefresh: store.load,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
                txt(tr('projects.mine', {'n': mine.length}), s: 13, w: FontWeight.w700),
                const SizedBox(height: 10),
                if (mine.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: txt(tr('projects.noneMine'), s: 11, c: kGrey)),
                for (final p in mine) tile(p),
                const SizedBox(height: 8),
                txt(tr('projects.received', {'n': received.length}), s: 13, w: FontWeight.w700),
                const SizedBox(height: 10),
                if (received.isEmpty) txt(tr('projects.noneReceived'), s: 11, c: kGrey),
                for (final p in received) tile(p),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _ProjectForm extends StatefulWidget {
  final Project? project;
  const _ProjectForm({this.project});
  @override
  State<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<_ProjectForm> {
  late final name = TextEditingController(text: widget.project?.name ?? '');
  late final desc = TextEditingController(text: widget.project?.description ?? '');
  late DateTime? due = widget.project?.dueDate;
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    desc.dispose();
    super.dispose();
  }

  void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> pickDue() async {
    final picked = await showDatePicker(context: context, initialDate: due ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (picked != null) setState(() => due = picked);
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      say(tr('projects.enterName'));
      return;
    }
    setState(() => saving = true);
    final p = widget.project;
    final ok = p == null
        ? await store.addProject(name.text.trim(), desc.text.trim(), due)
        : await store.updateProject(p, name.text.trim(), desc.text.trim(), due);
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      say(store.error ?? tr('projects.saveFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String hint) => InputDecoration(hintText: hint, hintStyle: const TextStyle(fontSize: 12, color: kGrey), filled: true, fillColor: kSoft, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      txt(widget.project == null ? tr('projects.new') : tr('projects.edit'), s: 17, w: FontWeight.w700),
      const SizedBox(height: 14),
      TextField(controller: name, style: const TextStyle(fontSize: 12), decoration: deco(tr('projects.name'))),
      const SizedBox(height: 10),
      TextField(controller: desc, maxLines: 2, style: const TextStyle(fontSize: 12), decoration: deco(tr('projects.desc'))),
      const SizedBox(height: 10),
      InkWell(
        onTap: pickDue,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            const Icon(Icons.calendar_today_outlined, size: 14, color: kGrey),
            const SizedBox(width: 8),
            Expanded(child: txt(due == null ? tr('projects.due') : fmtDate(due!), s: 11, c: due == null ? kGrey : kText)),
            if (due != null) InkWell(onTap: () => setState(() => due = null), child: const Icon(Icons.close, size: 14, color: kGrey)),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      bigBtn(saving ? tr('saving') : tr('projects.save'), saving ? () {} : save, icon: Icons.check),
      const SizedBox(height: 8),
      bigBtn(tr('cancel'), () => Navigator.pop(context), bg: kSoft, fg: kText),
    ]);
  }
}
