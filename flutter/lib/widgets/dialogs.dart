import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../models/message.dart';
import '../data/task_store.dart';
import '../screens/task_details_page.dart';
import '../utils/navigation.dart';
import 'common.dart';

void popup(BuildContext c, Widget child) => showDialog(
      context: c,
      builder: (_) => Dialog(backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [child]))),
    );

Widget optionTile(String t, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(onTap: f, child: Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)), child: txt(t, s: 12))),
    );

Widget filterChip(String label, bool on, VoidCallback f) => InkWell(
      onTap: f,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: on ? kPurple : kSoft, borderRadius: BorderRadius.circular(10)),
        child: txt(label, s: 11, c: on ? Colors.white : kText),
      ),
    );

Widget _cancel(BuildContext c) => Center(child: TextButton(onPressed: () => Navigator.pop(c), child: txt(tr('cancel'), s: 12, c: kGrey)));

void chooseOption(BuildContext c, ValueChanged<String> pick) => popup(
    c,
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      txt(tr('form.chooseCategory'), s: 17, w: FontWeight.w700),
      const SizedBox(height: 14),
      for (final o in kCategories) optionTile(trCat(o), () { pick(o); Navigator.pop(c); }),
      _cancel(c),
    ]));

void chooseProject(BuildContext c, List<Project> projects, ValueChanged<int?> pick) => popup(
    c,
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      txt(tr('form.chooseProject'), s: 17, w: FontWeight.w700),
      const SizedBox(height: 14),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280),
        child: SingleChildScrollView(
          child: Column(children: [
            optionTile(tr('form.noProject'), () { pick(null); Navigator.pop(c); }),
            for (final p in projects) optionTile(p.name, () { pick(p.id); Navigator.pop(c); }),
          ]),
        ),
      ),
      _cancel(c),
    ]));

/// Members of the chosen project (plus "unassigned")
void chooseAssignee(BuildContext c, List<Member> members, ValueChanged<int?> pick) => popup(
    c,
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      txt(tr('form.chooseAssignee'), s: 17, w: FontWeight.w700),
      const SizedBox(height: 14),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280),
        child: SingleChildScrollView(
          child: Column(children: [
            optionTile(tr('form.unassigned'), () { pick(null); Navigator.pop(c); }),
            for (final m in members) optionTile(m.id == store.me?.id ? '${m.name} (${tr('form.me')})' : m.name, () { pick(m.id); Navigator.pop(c); }),
          ]),
        ),
      ),
      _cancel(c),
    ]));

void confirmDelete(BuildContext c, VoidCallback onDelete, {bool project = false}) {
  final k = project ? 'del.project' : 'del.task';
  popup(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        txt(tr('${k}Title'), s: 17, w: FontWeight.w700),
        const SizedBox(height: 6),
        txt(tr('${k}Note'), s: 11, c: kGrey),
        const SizedBox(height: 16),
        bigBtn(tr('${k}Btn'), () { Navigator.pop(c); onDelete(); }, bg: const Color(0xFFC4605B)),
        const SizedBox(height: 8),
        bigBtn(tr('${k}Keep'), () => Navigator.pop(c), bg: kSoft, fg: kText),
      ]));
}

// ---------------- account: who am I, language, log out ----------------
void showAccount(BuildContext c) {
  final me = store.me;
  popup(
      c,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        txt(tr('account.title'), s: 17, w: FontWeight.w700),
        const SizedBox(height: 12),
        txt(me?.name ?? '', s: 14, w: FontWeight.w700),
        txt(me?.email ?? '', s: 11, c: kGrey),
        const SizedBox(height: 16),
        txt(tr('account.language'), s: 11, w: FontWeight.w600),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          filterChip('العربية', appLang.value == 'ar', () { Navigator.pop(c); setLang('ar'); }),
          filterChip('English', appLang.value == 'en', () { Navigator.pop(c); setLang('en'); }),
        ]),
        const SizedBox(height: 18),
        bigBtn(tr('auth.logout'), () { Navigator.pop(c); store.logout(); }, bg: const Color(0xFFFBE4E4), fg: const Color(0xFFE5484D), icon: Icons.logout),
      ]));
}

// ---------------- project members ----------------
void showMembers(BuildContext c, Project p) => popup(c, _MembersBody(project: p));

class _MembersBody extends StatefulWidget {
  final Project project;
  const _MembersBody({required this.project});
  @override
  State<_MembersBody> createState() => _MembersBodyState();
}

class _MembersBodyState extends State<_MembersBody> {
  final email = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    store.loadMembers(widget.project.id);
  }

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> invite() async {
    final v = email.text.trim();
    if (v.isEmpty || busy) return;
    setState(() => busy = true);
    final ok = await store.invite(widget.project.id, v);
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      email.clear();
      say(tr('members.invited'));
    } else {
      say(store.error ?? '');
    }
  }

  Future<void> remove(Member m) async {
    final leaving = m.id == store.me?.id;
    final ok = await store.removeMember(widget.project.id, m.id);
    if (!mounted) return;
    if (!ok) {
      say(store.error ?? '');
    } else if (leaving) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = widget.project;
          final list = store.members[p.id] ?? [];
          final iAmOwner = p.isMine;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            txt(p.name, s: 17, w: FontWeight.w700),
            txt(tr('members.title'), s: 11, c: kGrey),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(
                child: Column(children: [
                  if (list.isEmpty) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
                  for (final m in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        const CircleAvatar(radius: 14, backgroundColor: Color(0xFFD9CCF9), child: Icon(Icons.person, size: 16, color: kPurple)),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(m.name, s: 12, w: FontWeight.w600), txt(m.email, s: 10, c: kGrey)])),
                        if (m.isOwner) badge(tr('members.owner'), kPurple),
                        if (!m.isOwner && iAmOwner) IconButton(tooltip: tr('members.remove'), onPressed: () => remove(m), icon: const Icon(Icons.person_remove_outlined, size: 18, color: Color(0xFFE5484D))),
                      ]),
                    ),
                ]),
              ),
            ),
            if (iAmOwner) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    onSubmitted: (_) => invite(),
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(hintText: tr('members.email'), hintStyle: const TextStyle(fontSize: 11, color: kGrey), filled: true, fillColor: kSoft, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: busy ? null : invite, style: IconButton.styleFrom(backgroundColor: kPurple), icon: const Icon(Icons.person_add_alt_1, size: 18, color: Colors.white)),
              ]),
            ] else ...[
              const SizedBox(height: 10),
              bigBtn(tr('members.leave'), () {
                final me = store.me;
                if (me != null) remove(Member(id: me.id, name: me.name, email: me.email, role: 'member'));
              }, bg: const Color(0xFFFBE4E4), fg: const Color(0xFFE5484D), icon: Icons.logout),
            ],
            const SizedBox(height: 8),
            bigBtn(tr('gotIt'), () => Navigator.pop(context), bg: kSoft, fg: kText),
          ]);
        },
      );
}

// ---------------- notifications (loaded from the backend) ----------------
String _day(String? ymd) {
  final d = DateTime.tryParse(ymd ?? '');
  return d == null ? '' : fmtShort(d);
}

String _notifTitle(AppNotification n) => n.type == 'message' ? (n.projectName ?? '') : (n.taskTitle ?? '');

String _notifBody(AppNotification n) {
  switch (n.type) {
    case 'overdue':
      return tr('notif.overdue', {'d': _day(n.dueDate)});
    case 'today':
      return tr('notif.today');
    case 'soon':
      return tr('notif.soon', {'d': _day(n.dueDate)});
    default:
      return (n.count ?? 0) == 1 ? tr('notif.message1') : tr('notif.messages', {'n': n.count ?? 0});
  }
}

void showNotifications(BuildContext c) {
  final future = store.fetchNotifications();
  popup(
    c,
    FutureBuilder<List<AppNotification>>(
      future: future,
      builder: (ctx, snap) {
        Widget body;
        String title = tr('notif.title');
        if (snap.connectionState != ConnectionState.done) {
          body = const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
        } else if (snap.hasError) {
          body = txt(tr('notif.loadFailed'), s: 11, c: kGrey);
        } else {
          final list = snap.data ?? [];
          title = list.isEmpty ? tr('notif.upToDate') : list.length == 1 ? tr('notif.count1') : tr('notif.count', {'n': list.length});
          body = list.isEmpty
              ? txt(tr('notif.nothing'), s: 11, c: kGrey)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Column(children: [
                      for (final n in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SizedBox(
                            width: double.infinity,
                            child: card(
                              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Icon(n.type == 'message' ? Icons.chat_bubble_outline : n.type == 'overdue' ? Icons.error_outline : Icons.access_time, size: 14, color: n.type == 'overdue' ? const Color(0xFFE5484D) : kPurple),
                                  const SizedBox(width: 6),
                                  Expanded(child: txt(_notifTitle(n), s: 13, w: FontWeight.w600)),
                                ]),
                                const SizedBox(height: 2),
                                txt(_notifBody(n), s: 11, c: kGrey),
                                if (n.taskId != null)
                                  InkWell(
                                    onTap: () {
                                      final i = store.tasks.indexWhere((t) => t.id == n.taskId);
                                      if (i < 0) return;
                                      final task = store.tasks[i];
                                      Navigator.pop(ctx);
                                      Navigator.push(c, MaterialPageRoute(builder: (_) => TaskDetailsPage(task: task)));
                                    },
                                    child: Padding(padding: const EdgeInsets.only(top: 6), child: txt(tr('notif.viewTask'), s: 11, c: kPurple)),
                                  )
                                else if (n.type == 'message')
                                  InkWell(
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      currentTab.value = 1;
                                    },
                                    child: Padding(padding: const EdgeInsets.only(top: 6), child: txt(tr('notif.openChat'), s: 11, c: kPurple)),
                                  ),
                              ]),
                              color: kSoft,
                            ),
                          ),
                        ),
                    ]),
                  ),
                );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          txt(title, s: 17, w: FontWeight.w700),
          txt(tr('notif.nudge'), s: 11, c: kGrey),
          const SizedBox(height: 14),
          body,
          const SizedBox(height: 14),
          bigBtn(tr('gotIt'), () => Navigator.pop(ctx)),
        ]);
      },
    ),
  );
}

// ---------------- tasks filter (priority + project) ----------------
void showFilterDialog(BuildContext c, {required String? prio, required int? projectId, required void Function(String?, int?) onApply}) =>
    popup(c, _FilterForm(prio: prio, projectId: projectId, onApply: onApply));

class _FilterForm extends StatefulWidget {
  final String? prio;
  final int? projectId;
  final void Function(String?, int?) onApply;
  const _FilterForm({required this.prio, required this.projectId, required this.onApply});
  @override
  State<_FilterForm> createState() => _FilterFormState();
}

class _FilterFormState extends State<_FilterForm> {
  late String? prio = widget.prio;
  late int? projectId = widget.projectId;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      txt(tr('tasks.filter'), s: 17, w: FontWeight.w700),
      const SizedBox(height: 14),
      txt(tr('form.priority'), s: 11, w: FontWeight.w600),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        filterChip(tr('any'), prio == null, () => setState(() => prio = null)),
        for (final p in ['Low', 'Medium', 'High']) filterChip(trPrio(p), prio == p, () => setState(() => prio = p)),
      ]),
      const SizedBox(height: 14),
      txt(tr('form.project'), s: 11, w: FontWeight.w600),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        filterChip(tr('any'), projectId == null, () => setState(() => projectId = null)),
        for (final p in store.projects) filterChip(p.name, projectId == p.id, () => setState(() => projectId = p.id)),
      ]),
      const SizedBox(height: 18),
      bigBtn(tr('apply'), () { widget.onApply(prio, projectId); Navigator.pop(context); }),
      const SizedBox(height: 8),
      bigBtn(tr('tasks.clearFilters'), () { widget.onApply(null, null); Navigator.pop(context); }, bg: kSoft, fg: kText),
    ]);
  }
}
