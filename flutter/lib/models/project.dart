class Project {
  final int id, ownerId;
  final String name, description, ownerName, myRole; // myRole: 'owner' | 'member'
  final bool isMine; // true when I am the owner
  final DateTime? dueDate;
  final int taskCount, doneCount, progress, memberCount;

  const Project({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.description,
    required this.ownerName,
    required this.myRole,
    required this.isMine,
    required this.dueDate,
    required this.taskCount,
    required this.doneCount,
    required this.progress,
    required this.memberCount,
  });

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'] as int,
        ownerId: j['ownerId'] as int,
        name: j['name'] as String,
        description: (j['description'] ?? '') as String,
        ownerName: j['ownerName'] as String,
        myRole: (j['myRole'] ?? 'member') as String,
        isMine: j['isMine'] as bool,
        dueDate: j['dueDate'] == null ? null : DateTime.parse(j['dueDate'] as String),
        taskCount: j['taskCount'] as int,
        doneCount: j['doneCount'] as int,
        progress: j['progress'] as int,
        memberCount: (j['memberCount'] ?? 1) as int,
      );
}

class Member {
  final int id;
  final String name, email, role;
  const Member({required this.id, required this.name, required this.email, required this.role});

  bool get isOwner => role == 'owner';

  factory Member.fromJson(Map<String, dynamic> j) =>
      Member(id: j['id'] as int, name: j['name'] as String, email: j['email'] as String, role: j['role'] as String);
}
