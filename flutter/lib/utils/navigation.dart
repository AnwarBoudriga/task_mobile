import 'package:flutter/material.dart';
import '../screens/create_task_page.dart';

/// Selected bottom tab (0 Home, 1 Messages, 2 Tasks, 3 Calendar)
final ValueNotifier<int> currentTab = ValueNotifier<int>(0);

/// When set, the Tasks tab only shows the tasks of this project
final ValueNotifier<int?> projectFilterId = ValueNotifier<int?>(null);

void openCreate(BuildContext c, {DateTime? date, int? projectId}) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => CreateTaskPage(initialDate: date, initialProjectId: projectId)));

void showProjectTasks(int projectId) {
  projectFilterId.value = projectId;
  currentTab.value = 2;
}

void showAllTasks() {
  projectFilterId.value = null;
  currentTab.value = 2;
}
