import 'package:flutter/material.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import '../models/task.dart';
import '../data/task_store.dart';
import '../widgets/common.dart';
import '../utils/navigation.dart';
import 'task_details_page.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  late DateTime sel = DateTime.now();

  void goto(DateTime m) {
    final now = DateTime.now();
    setState(() {
      month = DateTime(m.year, m.month, 1);
      sel = (m.year == now.year && m.month == now.month) ? now : DateTime(m.year, m.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final now = DateTime.now();
    final offset = DateTime(month.year, month.month, 1).weekday - 1; // Monday first
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final dayTasks = store.tasks.where((t) => sameDay(t.dueDate, sel)).toList();
    bool hasTasks(DateTime d) => store.tasks.any((t) => sameDay(t.dueDate, d));

    Widget item(Task t) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TaskDetailsPage(task: t))),
            child: card(Row(children: [
              Container(width: 3, height: 34, color: statusColor(t.status)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(t.title, s: 12, w: FontWeight.w600), txt(t.projectName == null ? trCat(t.category) : '${trCat(t.category)} • ${t.projectName}', s: 10, c: kGrey)])),
              badge(trStatus(t.status), statusColor(t.status)),
            ]), p: const EdgeInsets.all(10)),
          ),
        );

    return Bg(
      child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
        header(context, tr('cal.title'), back: false, trailing: circleBtn(Icons.add, () => openCreate(context, date: sel))),
        if (store.error != null) errorBanner(store.error!, store.load),
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: txt(tr('cal.subtitle'), s: 11, c: kGrey)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: card(Column(children: [
            Row(children: [
              txt(monthTitle(month), s: 14, w: FontWeight.w700),
              const Spacer(),
              InkWell(onTap: () => goto(DateTime(month.year, month.month - 1, 1)), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.chevron_left, color: kPurple))),
              const SizedBox(width: 4),
              InkWell(onTap: () => goto(DateTime(month.year, month.month + 1, 1)), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.chevron_right, color: kPurple))),
            ]),
            const SizedBox(height: 10),
            Row(children: [for (final d in tr('cal.days').split(',')) Expanded(child: Center(child: txt(d, s: 10, c: kGrey)))]),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (int k = 0; k < offset; k++) const SizedBox(),
                for (int d = 1; d <= daysInMonth; d++)
                  Builder(builder: (context) {
                    final date = DateTime(month.year, month.month, d);
                    final selected = sameDay(date, sel);
                    final today = sameDay(date, now);
                    return InkWell(
                      onTap: () => setState(() => sel = date),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: selected ? kPurple : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: today && !selected ? kPurple : Colors.transparent),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          txt('$d', s: 11, w: selected || today ? FontWeight.w700 : FontWeight.w400, c: selected ? Colors.white : kText),
                          if (hasTasks(date)) Container(width: 3, height: 3, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(color: selected ? Colors.white : kPurple, shape: BoxShape.circle)),
                        ]),
                      ),
                    );
                  }),
              ],
            ),
          ])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [txt(sameDay(sel, now) ? tr('cal.today') : tr('cal.tasks'), s: 15, w: FontWeight.w700), txt(fmtDayLong(sel), s: 10, c: kGrey)]),
            badge(dayTasks.length == 1 ? tr('cal.one') : tr('cal.many', {'n': dayTasks.length}), kPurple),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: dayTasks.isEmpty
              ? Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Center(child: txt(tr('cal.none'), s: 11, c: kGrey)))
              : Column(children: [for (final t in dayTasks) item(t)]),
        ),
      ]),
    );
  }
}
