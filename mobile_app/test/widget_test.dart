import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/main.dart';

void main() {
  testWidgets('Home screen shows the welcome message', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));

    expect(find.text('TrackoraSpy'), findsWidgets);
    expect(find.text('Welcome to TrackoraSpy!'), findsOneWidget);
  });
}
