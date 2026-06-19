import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astrocare_app/main.dart';

void main() {
  testWidgets('AstroCare app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const AstroCareApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
