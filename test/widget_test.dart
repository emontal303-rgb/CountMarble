import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:count_marble/app.dart';

void main() {
  testWidgets('CountMarbleApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: CountMarbleApp()));
    await tester.pump();
    expect(find.byType(CountMarbleApp), findsOneWidget);
  });
}
