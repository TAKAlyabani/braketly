import 'package:material_ui/material_ui.dart';

import '../../repositories/app_repositories.dart';

/// Exposes [AppRepositories] to the widget tree.
class RepositoriesScope extends InheritedWidget {
  const RepositoriesScope({
    super.key,
    required this.repositories,
    required super.child,
  });

  final AppRepositories repositories;

  static AppRepositories of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<RepositoriesScope>();
    assert(scope != null, 'No RepositoriesScope found in the widget tree.');
    return scope!.repositories;
  }

  @override
  bool updateShouldNotify(RepositoriesScope oldWidget) =>
      !identical(repositories, oldWidget.repositories);
}
