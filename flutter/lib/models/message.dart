class AppUser {
  final int id;
  final String name, email;
  const AppUser({required this.id, required this.name, required this.email});

  factory AppUser.fromJson(Map<String, dynamic> j) =>
      AppUser(id: j['id'] as int, name: j['name'] as String, email: j['email'] as String);
}

class ChatMessage {
  final int id, projectId;
  final String projectName, senderName, text;
  final DateTime? createdAt; // local time of the phone
  final bool mine;
  const ChatMessage({
    required this.id,
    required this.projectId,
    required this.projectName,
    required this.senderName,
    required this.text,
    required this.createdAt,
    required this.mine,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] as int,
        projectId: j['projectId'] as int,
        projectName: j['projectName'] as String,
        senderName: j['senderName'] as String,
        text: j['text'] as String,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal(),
        mine: j['mine'] as bool,
      );

  /// 'HH:MM' in the phone's time zone
  String get time {
    final d = createdAt;
    return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

/// type: overdue | today | soon (a task)  /  message (unread chat messages of a project).
/// The server sends data only; the text is built on the phone so it follows the app language.
class AppNotification {
  final String type;
  final int? taskId, projectId, count;
  final String? taskTitle, dueDate, projectName;
  const AppNotification({required this.type, this.taskId, this.projectId, this.count, this.taskTitle, this.dueDate, this.projectName});

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        type: j['type'] as String,
        taskId: j['taskId'] as int?,
        projectId: j['projectId'] as int?,
        count: j['count'] as int?,
        taskTitle: j['taskTitle'] as String?,
        dueDate: j['dueDate'] as String?,
        projectName: j['projectName'] as String?,
      );
}
