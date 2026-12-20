import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'repositories/app_repositories.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // TODO(Phase 2): Return AppRepositories.api(baseUrl: AppConfig.apiBaseUrl) when useMockBackend is false.
  final repositories = AppRepositories.mock();

  runApp(BraketlyApp(repositories: repositories));
}
