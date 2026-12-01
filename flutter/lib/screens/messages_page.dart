import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../data/task_store.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final input = TextEditingController();
  final scroll = ScrollController();
  Timer? timer;
  int? filterId; // null = all projects
  int? composeId;
  int lastCount = -1;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    // refresh messages every 10s while this tab is visible
    currentTab.addListener(_onTab);
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (currentTab.value == 1) store.loadMessages(quiet: true);
    });
  }

  void _onTab() {
    if (currentTab.value == 1) store.markAllRead();
  }

  @override
  void dispose() {
    currentTab.removeListener(_onTab);
    timer?.cancel();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  int? get target {
    if (filterId != null) return filterId;
    if (composeId != null && store.projectById(composeId) != null) return composeId;
    return store.projects.isNotEmpty ? store.projects.first.id : null;
  }

  Future<void> send() async {
    final text = input.text.trim();
    final pid = target;
    if (text.isEmpty || pid == null || sending) return;
    setState(() => sending = true);
    final ok = await store.sendMessage(pid, text);
    if (!mounted) return;
    setState(() => sending = false);
    if (ok) {
      input.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(store.error ?? tr('msg.sendFailed'))));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final visible = store.messages.where((m) => filterId == null || m.projectId == filterId).toList();
    if (visible.length != lastCount) {
      lastCount = visible.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
    final pid = target;

    return Bg(
      child: Column(children: [
        header(context, tr('msg.title'), back: false, trailing: circleBtn(Icons.refresh, store.loadMessages)),
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 10), child: Align(alignment: AlignmentDirectional.centerStart, child: txt(tr('msg.subtitle'), s: 11, c: kGrey))),
        SizedBox(
          height: 36,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: filterChip(tr('all'), filterId == null, () => setState(() => filterId = null))),
            for (final p in store.projects)
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: filterChip(p.name, filterId == p.id, () => setState(() { filterId = p.id; composeId = p.id; }))),
          ]),
        ),
        if (store.error != null) errorBanner(store.error!, store.load),
        Expanded(
          child: RefreshIndicator(
            onRefresh: store.loadMessages,
            child: ListView(controller: scroll, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
              if (visible.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: txt(tr('msg.none'), s: 11, c: kGrey))),
              for (final m in visible)
                Align(
                  alignment: m.mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: m.mine ? kPurple : Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      txt(m.mine ? tr('msg.you', {'p': m.projectName}) : tr('msg.from', {'s': m.senderName, 'p': m.projectName}), s: 10, w: FontWeight.w600, c: m.mine ? Colors.white70 : kPurple),
                      const SizedBox(height: 3),
                      txt(m.text, s: 12, c: m.mine ? Colors.white : kText),
                      const SizedBox(height: 3),
                      txt(m.time, s: 9, c: m.mine ? Colors.white60 : kGrey),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (store.projects.isEmpty)
              Padding(padding: const EdgeInsets.all(6), child: txt(tr('msg.needProject'), s: 11, c: kGrey))
            else ...[
              Row(children: [
                const Icon(Icons.folder_outlined, size: 14, color: kGrey),
                const SizedBox(width: 6),
                txt(tr('msg.sendTo'), s: 10, c: kGrey),
                const SizedBox(width: 6),
                Expanded(
                  child: DropdownButton<int>(
                    value: pid,
                    isExpanded: true,
                    isDense: true,
                    underline: const SizedBox(),
                    style: const TextStyle(fontSize: 11, color: kText),
                    items: [for (final p in store.projects) DropdownMenuItem<int>(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => setState(() { composeId = v; if (filterId != null) filterId = v; }),
                  ),
                ),
              ]),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    onSubmitted: (_) => send(),
                    textInputAction: TextInputAction.send,
                    style: const TextStyle(fontSize: 12),
                    decoration: InputDecoration(hintText: tr('msg.hint'), hintStyle: const TextStyle(fontSize: 12, color: kGrey), filled: true, fillColor: kSoft, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: send,
                  child: Container(width: 42, height: 42, decoration: const BoxDecoration(color: kPurple, shape: BoxShape.circle), child: sending ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send, color: Colors.white, size: 18)),
                ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}
