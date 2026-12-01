import '../l10n/strings.dart';

const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _monthsEnShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
// Tunisian month names; digits stay Latin (0-9)
const _monthsAr = ['جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان', 'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _weekdaysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

String _month(DateTime d, {bool short = false}) => isArabic ? _monthsAr[d.month - 1] : (short ? _monthsEnShort : _monthsEn)[d.month - 1];

/// 'Nov 28, 2026'  /  '28 نوفمبر 2026'
String fmtDate(DateTime d) => isArabic ? '${d.day} ${_month(d)} ${d.year}' : '${_month(d, short: true)} ${d.day.toString().padLeft(2, '0')}, ${d.year}';

/// 'Nov 28'  /  '28 نوفمبر'
String fmtShort(DateTime d) => isArabic ? '${d.day} ${_month(d)}' : '${_month(d, short: true)} ${d.day.toString().padLeft(2, '0')}';

/// 'November 28, 2026'  /  '28 نوفمبر 2026'
String fmtLong(DateTime d) => isArabic ? '${d.day} ${_month(d)} ${d.year}' : '${_month(d)} ${d.day}, ${d.year}';

/// 'Saturday, 28 November'  /  'السبت، 28 نوفمبر'
String fmtDayLong(DateTime d) => '${(isArabic ? _weekdaysAr : _weekdaysEn)[d.weekday - 1]}${isArabic ? '،' : ','} ${d.day} ${_month(d)}';

/// 'November 2026'  /  'نوفمبر 2026'
String monthTitle(DateTime d) => '${_month(d)} ${d.year}';

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// 'YYYY-MM-DD' (format used by the API / MySQL DATE)
String apiDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Server timestamps are ISO 8601 in UTC ('...Z'); shown in the phone's time zone.
DateTime? _parseStamp(dynamic v) => v == null ? null : DateTime.tryParse(v.toString().replaceFirst(' ', 'T'))?.toLocal();

class ChecklistItem {
  final int id;
  String text;
  bool done;
  ChecklistItem({required this.id, required this.text, this.done = false});

  factory ChecklistItem.fromJson(Map<String, dynamic> j) =>
      ChecklistItem(id: j['id'] as int, text: j['text'] as String, done: j['done'] as bool);
}

class Task {
  int? id;
  String title, desc, status, priority, category;
  DateTime startDate, dueDate;
  int? projectId, assigneeId;
  String? projectName, createdByName, assigneeName;
  bool canManage, canContribute; // what the logged-in user may do with this task (decided by the server)
  DateTime? createdAt;
  List<ChecklistItem> checklist;

  Task({
    this.id,
    required this.title,
    this.desc = '',
    this.status = 'To do',
    this.priority = 'Medium',
    this.category = 'Design',
    DateTime? startDate,
    DateTime? dueDate,
    this.projectId,
    this.assigneeId,
    this.projectName,
    this.createdByName,
    this.assigneeName,
    this.canManage = true,
    this.canContribute = true,
    this.createdAt,
    List<ChecklistItem>? checklist,
  })  : startDate = startDate ?? DateTime.now(),
        dueDate = dueDate ?? DateTime.now(),
        checklist = checklist ?? [];

  /// Deadline as shown in the UI
  String get date => fmtDate(dueDate);

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as int,
        title: j['title'] as String,
        desc: (j['desc'] ?? '') as String,
        status: j['status'] as String,
        priority: j['priority'] as String,
        category: j['category'] as String,
        startDate: DateTime.parse(j['startDate'] as String),
        dueDate: DateTime.parse(j['dueDate'] as String),
        projectId: j['projectId'] as int?,
        assigneeId: j['assigneeId'] as int?,
        projectName: j['projectName'] as String?,
        createdByName: j['createdByName'] as String?,
        assigneeName: j['assigneeName'] as String?,
        canManage: (j['canManage'] ?? true) as bool,
        canContribute: (j['canContribute'] ?? true) as bool,
        createdAt: _parseStamp(j['createdAt']),
        checklist: j['checklist'] is List
            ? (j['checklist'] as List).map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>)).toList()
            : <ChecklistItem>[],
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'desc': desc,
        'status': status,
        'priority': priority,
        'category': category,
        'startDate': apiDate(startDate),
        'dueDate': apiDate(dueDate),
        'projectId': projectId, // null = no project
        'assigneeId': assigneeId, // null = nobody
      };

  /// Copy server values into this instance (keeps open screens in sync). Checklist is not touched.
  void copyFrom(Task o) {
    id = o.id;
    title = o.title;
    desc = o.desc;
    status = o.status;
    priority = o.priority;
    category = o.category;
    startDate = o.startDate;
    dueDate = o.dueDate;
    projectId = o.projectId;
    assigneeId = o.assigneeId;
    projectName = o.projectName;
    createdByName = o.createdByName;
    assigneeName = o.assigneeName;
    canManage = o.canManage;
    canContribute = o.canContribute;
    createdAt = o.createdAt;
  }
}
