import 'package:flutter_test/flutter_test.dart';

/// Pumps frames until [condition] becomes `true`, failing fast with a
/// descriptive [TestFailure] if [maxAttempts] is exceeded.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxAttempts = 60,
  Duration step = const Duration(milliseconds: 25),
  String description = 'expected condition',
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (condition()) return;
    await tester.pump(step);
  }
  if (!condition()) {
    throw TestFailure(
      'Timed out after ${maxAttempts * step.inMilliseconds}ms waiting for $description.',
    );
  }
}

/// Pumps frames until [finder] matches at least one widget.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxAttempts = 60,
  Duration step = const Duration(milliseconds: 25),
}) {
  return pumpUntil(
    tester,
    () => finder.evaluate().isNotEmpty,
    maxAttempts: maxAttempts,
    step: step,
    description: 'widget matching $finder',
  );
}
