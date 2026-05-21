import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cp1/main.dart';
import 'package:cp1/screens/login_screen.dart';

void main() {
  testWidgets('Login screen renders Admin and Auditor buttons', (WidgetTester tester) async {
    await tester.pumpWidget(const SentinelApp());

    // Verify system title
    expect(find.text('THE SENTINEL'), findsOneWidget);
    
    // Verify specific login options
    expect(find.text('ADMIN OPERATIONS'), findsOneWidget);
    expect(find.text('AUDITOR INTERFACE'), findsOneWidget);
  });

  testWidgets('Tapping Admin button shows PIN dialog', (WidgetTester tester) async {
    await tester.pumpWidget(const SentinelApp());

    // Tap Admin operations
    await tester.tap(find.text('ADMIN OPERATIONS'));
    await tester.pump();

    // Verify PIN dialog appears
    expect(find.text('SECURITY CLEARANCE'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Tapping Auditor button shows PIN dialog', (WidgetTester tester) async {
    await tester.pumpWidget(const SentinelApp());

    // Tap Auditor interface
    await tester.tap(find.text('AUDITOR INTERFACE'));
    await tester.pump();

    // Verify PIN dialog appears
    expect(find.text('SECURITY CLEARANCE'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
