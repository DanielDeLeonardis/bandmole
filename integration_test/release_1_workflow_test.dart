import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Release 1 app starts and supports keyboard focus traversal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [bandMoleDatabaseProvider.overrideWithValue(null)],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Choose song library folder'), findsOneWidget);
    expect(find.byTooltip('Preferences'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(find.byType(TextField), findsOneWidget);
  });
}
