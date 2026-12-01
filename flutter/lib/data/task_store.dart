import 'package:flutter/foundation.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../models/message.dart';
import '../l10n/strings.dart';
import '../services/api_service.dart';
import '../services/session.dart';

enum AuthStatus { unknown, loggedOut, loggedIn }

/// Single source of truth for the UI. Talks to the backend through ApiService.
class TaskStore extends ChangeNotifier {
  final _api = ApiService();

  List<Task> tasks = [];
  List<Project> projects = [];
  List<ChatMessage> messages = [];
  Map<int, List<Member>> members = {}; // project id -> members (loaded on demand)
  AppUser? me;
  AuthStatus authStatus = AuthStatus.unknown;
  bool loading = false;
  String? error;

  TaskStore() {
    ApiService.onUnauthorized = () {
      if (authStatus == AuthStatus.loggedIn) _signOut(message: tr('auth.expired'));
    };
  }

  // ---------- authentication ----------
  /// Called once at start: restores the saved login if the server still accepts it.
  Future<void> bootstrap() async {
    await Session.load();
    if (Session.token == null) {
      authStatus = AuthStatus.loggedOut;
      notifyListeners();
      return;
    }
    try {
      me = await _api.getMe();
      authStatus = AuthStatus.loggedIn;
      notifyListeners();
      await load();
    } catch (e) {
      if (e is ApiException && e.status == 401) {
        await _signOut();
      } else {
        // server unreachable: stay logged in, the screens show the retry banner
        authStatus = AuthStatus.loggedIn;
        error = _msg(e);
        notifyListeners();
      }
    }
  }

  /// Returns null on success, otherwise the error message to show.
  Future<String?> login(String email, String password) => _authenticate(() => _api.login(email, password));

  Future<String?> register(String name, String email, String password) => _authenticate(() => _api.register(name, email, password));

  Future<String?> _authenticate(Future<AppUser> Function() call) async {
    try {
      me = await call();
      authStatus = AuthStatus.loggedIn;
      error = null;
      notifyListeners();
      await load();
      return null;
    } catch (e) {
      return _msg(e);
    }
  }

  Future<void> logout() => _signOut();

  Future<void> _signOut({String? message}) async {
    await Session.clear();
    tasks = [];
    projects = [];
    messages = [];
    members = {};
    me = null;
    error = message;
    authStatus = AuthStatus.loggedOut;
    notifyListeners();
  }

  // ---- computed values ----
  int get total => tasks.length;
  int get completed => tasks.where((t) => t.status == 'Completed').length;
  int get pending => total - completed;
  int get dueToday {
    final n = DateTime.now();
    return tasks.where((t) => sameDay(t.dueDate, n)).length;
  }

  /// unfinished tasks that are overdue or due within 3 days (red dot on the bell)
  int get alertCount {
    final n = DateTime.now();
    final limit = DateTime(n.year, n.month, n.day).add(const Duration(days: 4));
    return tasks.where((t) => t.assigneeId == me?.id && t.status != 'Completed' && t.dueDate.isBefore(limit)).length;
  }

  List<Project> get myProjects => projects.where((p) => p.isMine).toList();
  List<Project> get receivedProjects => projects.where((p) => !p.isMine).toList();

  Project? projectById(int? id) {
    if (id == null) return null;
    for (final p in projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  String _msg(Object e) => e is ApiException ? e.message : '${tr('err.unexpected')}: $e';

  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      final r = await Future.wait<Object>([_api.getTasks(), _api.getProjects(), _api.getMessages()]);
      tasks = r[0] as List<Task>;
      projects = r[1] as List<Project>;
      messages = r[2] as List<ChatMessage>;
      error = null;
    } catch (e) {
      error = _msg(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Runs an API action; returns true on success, otherwise stores the error.
  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      error = null;
      notifyListeners();
      return true;
    } catch (e) {
      error = _msg(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> _refreshProjects() async {
    try {
      projects = await _api.getProjects();
    } catch (_) {}
  }

  // ---------- tasks ----------
  Future<bool> add(Task t) => _run(() async {
        tasks.insert(0, await _api.createTask(t));
        await _refreshProjects();
      });

  Future<bool> update(Task t) => _run(() async {
        t.copyFrom(await _api.updateTask(t));
        await _refreshProjects();
      });

  Future<bool> setStatus(Task t, String status) => _run(() async {
        t.copyFrom(await _api.updateStatus(t.id!, status));
        await _refreshProjects();
      });

  Future<bool> remove(Task t) => _run(() async {
        await _api.deleteTask(t.id!);
        tasks.remove(t);
        await _refreshProjects();
      });

  // ---------- checklist ----------
  Future<void> loadChecklist(Task t) async {
    if (t.id == null) return;
    try {
      t.checklist = await _api.getChecklist(t.id!);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> addCheck(Task t, String text) => _run(() async => t.checklist.add(await _api.addCheck(t.id!, text)));

  Future<bool> toggleCheck(Task t, ChecklistItem item) => _run(() async {
        final u = await _api.setCheckDone(item.id, !item.done);
        item.done = u.done;
      });

  Future<bool> removeCheck(Task t, ChecklistItem item) => _run(() async {
        await _api.deleteCheck(item.id);
        t.checklist.remove(item);
      });

  // ---------- projects ----------
  Future<bool> addProject(String name, String description, DateTime? due) =>
      _run(() async => projects.add(await _api.createProject(name, description, due)));

  Future<bool> updateProject(Project p, String name, String description, DateTime? due) => _run(() async {
        await _api.updateProject(p.id, name, description, due);
        projects = await _api.getProjects();
        tasks = await _api.getTasks(); // task cards show the project name
      });

  Future<bool> removeProject(Project p) => _run(() async {
        await _api.deleteProject(p.id);
        projects = await _api.getProjects();
        tasks = await _api.getTasks(); // its tasks stay, without a project
      });

  // ---------- members ----------
  Future<void> loadMembers(int projectId) async {
    try {
      members[projectId] = await _api.getMembers(projectId);
      notifyListeners();
    } catch (e) {
      error = _msg(e);
      notifyListeners();
    }
  }

  Future<bool> invite(int projectId, String email) => _run(() async {
        await _api.inviteMember(projectId, email);
        members[projectId] = await _api.getMembers(projectId);
        projects = await _api.getProjects(); // member count
      });

  Future<bool> removeMember(int projectId, int userId) => _run(() async {
        await _api.removeMember(projectId, userId);
        if (userId == me?.id) {
          // I left: the project disappears from my lists
          members.remove(projectId);
          projects = await _api.getProjects();
          tasks = await _api.getTasks();
        } else {
          members[projectId] = await _api.getMembers(projectId);
          tasks = await _api.getTasks(); // tasks of the removed member become unassigned
        }
      });

  // ---------- messages ----------
  Future<void> loadMessages({bool quiet = false}) async {
    try {
      messages = await _api.getMessages();
      notifyListeners();
    } catch (e) {
      if (!quiet) {
        error = _msg(e);
        notifyListeners();
      }
    }
  }

  Future<bool> sendMessage(int projectId, String text) => _run(() async => messages.add(await _api.sendMessage(projectId, text)));

  /// Tells the server I have seen the messages of all my projects (clears the unread notifications)
  Future<void> markAllRead() async {
    for (final p in projects) {
      try {
        await _api.markRead(p.id);
      } catch (_) {}
    }
  }

  // ---------- notifications ----------
  Future<List<AppNotification>> fetchNotifications() => _api.getNotifications();
}

final store = TaskStore();
