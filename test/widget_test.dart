import 'package:esports_hub/app.dart';
import 'package:esports_hub/repositories/app_repositories.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Braketly boots to the login screen when logged out',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(BraketlyApp(repositories: AppRepositories.mock()));
    await tester.pumpAndSettle();

    expect(find.text('Braketly'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
  });
}
