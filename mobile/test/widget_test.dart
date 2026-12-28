import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sikika/main.dart';

void main() {
  testWidgets('Manual communication opens without backend', (tester) async {
    await tester.pumpWidget(const SikikaApp());
    expect(find.text('Communication studio'), findsOneWidget);
    expect(find.text('Connect the AI backend'), findsOneWidget);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Python backend'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
