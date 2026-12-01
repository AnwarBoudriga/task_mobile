import 'package:flutter_test/flutter_test.dart';
import 'package:task_app/l10n/strings.dart';
import 'package:task_app/models/task.dart';

void main() {
  test('Arabic has every English key (server messages "srv.*" are Arabic-only on purpose)', () {
    final en = kStrings['en']!.keys.toSet();
    final ar = kStrings['ar']!.keys.where((k) => !k.startsWith('srv.')).toSet();
    expect(en.difference(ar), isEmpty, reason: 'missing in Arabic');
    expect(ar.difference(en), isEmpty, reason: 'missing in English');
  });

  test('placeholders are the same in both languages', () {
    final re = RegExp(r'\{(\w+)\}');
    for (final k in kStrings['en']!.keys) {
      final a = re.allMatches(kStrings['en']![k]!).map((m) => m.group(1)).toSet();
      final b = re.allMatches(kStrings['ar']![k]!).map((m) => m.group(1)).toSet();
      expect(a, b, reason: k);
    }
  });

  test('tr() fills placeholders and falls back to the key', () {
    appLang.value = 'en';
    expect(tr('proj.counts', {'n': 3, 'd': 1}), '3 tasks • 1 done');
    expect(tr('no.such.key'), 'no.such.key');
    appLang.value = 'ar';
    expect(tr('status.Completed'), 'مكتملة');
  });

  test('dates are shown with Tunisian month names and Latin digits in Arabic', () {
    appLang.value = 'ar';
    expect(fmtDate(DateTime(2026, 11, 28)), '28 نوفمبر 2026');
    expect(fmtShort(DateTime(2026, 1, 5)), '5 جانفي');
    appLang.value = 'en';
    expect(fmtDate(DateTime(2026, 11, 28)), 'Nov 28, 2026');
  });

  test('Task.fromJson reads the assignee and permissions; toJson sends the assignee', () {
    final t = Task.fromJson({
      'id': 1, 'title': 'A', 'desc': '', 'status': 'To do', 'priority': 'Low', 'category': 'Design',
      'startDate': '2026-03-10', 'dueDate': '2026-03-20', 'projectId': 10, 'assigneeId': 2, 'assigneeName': 'Olivia',
      'canManage': false, 'canContribute': true, 'createdAt': '2026-03-01T10:00:00Z',
    });
    expect(t.assigneeId, 2);
    expect(t.canManage, isFalse);
    expect(t.canContribute, isTrue);
    expect(t.toJson()['assigneeId'], 2);
    expect(t.createdAt!.isUtc, isFalse); // converted to the phone time zone
  });
}
