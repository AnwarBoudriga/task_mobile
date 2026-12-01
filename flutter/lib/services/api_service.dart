import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../l10n/strings.dart';
import '../models/task.dart';
import '../models/project.dart';
import '../models/message.dart';
import 'session.dart';

/// Environments are chosen at build time, nothing to edit in the code:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000/api      (phone on Wi-Fi)
///   flutter build apk --dart-define=API_BASE_URL=https://api.example.com/api (production: use https)
/// Without it: Android emulator -> 10.0.2.2, everything else -> localhost
/// (USB phone: run `adb reverse tcp:3000 tcp:3000` once).
const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

String get apiBaseUrl {
  if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:3000/api';
  return 'http://localhost:3000/api';
}

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

class ApiService {
  /// Called when the server rejects the token (expired / user deleted). Set by the store.
  static void Function()? onUnauthorized;

  static const _timeout = Duration(seconds: 10);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (Session.token != null) 'Authorization': 'Bearer ${Session.token}',
      };

  Uri _u(String path) => Uri.parse('$apiBaseUrl$path');

  /// Server errors are English; show the Arabic text when we have one.
  String _localized(String serverMessage) => kStrings[appLang.value]?['srv.$serverMessage'] ?? serverMessage;

  Future<http.Response> _send(Future<http.Response> Function() call, {bool auth = true}) async {
    try {
      final r = await call().timeout(_timeout);
      if (r.statusCode >= 400) {
        String msg = tr('err.server', {'c': r.statusCode});
        try {
          final m = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['error'] as String?;
          if (m != null) msg = _localized(m);
        } catch (_) {}
        if (r.statusCode == 401 && auth) onUnauthorized?.call();
        throw ApiException(msg, r.statusCode);
      }
      return r;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(tr('err.network', {'u': apiBaseUrl}));
    }
  }

  dynamic _body(http.Response r) => jsonDecode(utf8.decode(r.bodyBytes));
  Map<String, dynamic> _map(http.Response r) => _body(r) as Map<String, dynamic>;
  List<Map<String, dynamic>> _list(http.Response r) => (_body(r) as List).map((e) => e as Map<String, dynamic>).toList();

  // ---------- auth ----------
  Future<AppUser> _authenticate(String path, Map<String, dynamic> body) async {
    final j = _map(await _send(() => http.post(_u(path), headers: _headers, body: jsonEncode(body)), auth: false));
    await Session.save(j['token'] as String);
    return AppUser.fromJson(j['user'] as Map<String, dynamic>);
  }

  Future<AppUser> login(String email, String password) => _authenticate('/auth/login', {'email': email, 'password': password});

  Future<AppUser> register(String name, String email, String password) =>
      _authenticate('/auth/register', {'name': name, 'email': email, 'password': password});

  Future<AppUser> getMe() async => AppUser.fromJson(_map(await _send(() => http.get(_u('/auth/me'), headers: _headers))));

  // ---------- tasks ----------
  Future<List<Task>> getTasks() async => _list(await _send(() => http.get(_u('/tasks'), headers: _headers))).map(Task.fromJson).toList();

  Future<Task> createTask(Task t) async =>
      Task.fromJson(_map(await _send(() => http.post(_u('/tasks'), headers: _headers, body: jsonEncode(t.toJson())))));

  /// PUT replaces the whole task
  Future<Task> updateTask(Task t) async =>
      Task.fromJson(_map(await _send(() => http.put(_u('/tasks/${t.id}'), headers: _headers, body: jsonEncode(t.toJson())))));

  Future<Task> updateStatus(int id, String status) async =>
      Task.fromJson(_map(await _send(() => http.patch(_u('/tasks/$id'), headers: _headers, body: jsonEncode({'status': status})))));

  Future<void> deleteTask(int id) async {
    await _send(() => http.delete(_u('/tasks/$id'), headers: _headers));
  }

  // ---------- checklist ----------
  Future<List<ChecklistItem>> getChecklist(int taskId) async =>
      _list(await _send(() => http.get(_u('/tasks/$taskId/checklist'), headers: _headers))).map(ChecklistItem.fromJson).toList();

  Future<ChecklistItem> addCheck(int taskId, String text) async => ChecklistItem.fromJson(
      _map(await _send(() => http.post(_u('/tasks/$taskId/checklist'), headers: _headers, body: jsonEncode({'text': text})))));

  Future<ChecklistItem> setCheckDone(int itemId, bool done) async => ChecklistItem.fromJson(
      _map(await _send(() => http.patch(_u('/checklist/$itemId'), headers: _headers, body: jsonEncode({'done': done})))));

  Future<void> deleteCheck(int itemId) async {
    await _send(() => http.delete(_u('/checklist/$itemId'), headers: _headers));
  }

  // ---------- projects ----------
  Future<List<Project>> getProjects() async => _list(await _send(() => http.get(_u('/projects'), headers: _headers))).map(Project.fromJson).toList();

  Map<String, dynamic> _projectBody(String name, String description, DateTime? due) =>
      {'name': name, 'description': description, 'dueDate': due == null ? null : apiDate(due)};

  Future<Project> createProject(String name, String description, DateTime? due) async => Project.fromJson(
      _map(await _send(() => http.post(_u('/projects'), headers: _headers, body: jsonEncode(_projectBody(name, description, due))))));

  Future<Project> updateProject(int id, String name, String description, DateTime? due) async => Project.fromJson(
      _map(await _send(() => http.put(_u('/projects/$id'), headers: _headers, body: jsonEncode(_projectBody(name, description, due))))));

  Future<void> deleteProject(int id) async {
    await _send(() => http.delete(_u('/projects/$id'), headers: _headers));
  }

  // ---------- members ----------
  Future<List<Member>> getMembers(int projectId) async =>
      _list(await _send(() => http.get(_u('/projects/$projectId/members'), headers: _headers))).map(Member.fromJson).toList();

  Future<Member> inviteMember(int projectId, String email) async => Member.fromJson(
      _map(await _send(() => http.post(_u('/projects/$projectId/members'), headers: _headers, body: jsonEncode({'email': email})))));

  Future<void> removeMember(int projectId, int userId) async {
    await _send(() => http.delete(_u('/projects/$projectId/members/$userId'), headers: _headers));
  }

  // ---------- messages ----------
  Future<List<ChatMessage>> getMessages() async =>
      _list(await _send(() => http.get(_u('/messages?limit=100'), headers: _headers))).map(ChatMessage.fromJson).toList();

  Future<ChatMessage> sendMessage(int projectId, String text) async => ChatMessage.fromJson(
      _map(await _send(() => http.post(_u('/messages'), headers: _headers, body: jsonEncode({'projectId': projectId, 'text': text})))));

  Future<void> markRead(int projectId) async {
    await _send(() => http.post(_u('/messages/read'), headers: _headers, body: jsonEncode({'projectId': projectId})));
  }

  // ---------- notifications ----------
  Future<List<AppNotification>> getNotifications() async =>
      _list(await _send(() => http.get(_u('/notifications'), headers: _headers))).map(AppNotification.fromJson).toList();
}
