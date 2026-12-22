import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/feedback/ongkirin_feedback.dart';

void main() {
  testWidgets('feedback message animates into the success state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OngkirinAnimatedFeedback(
            message: 'Login berhasil.',
            tone: OngkirinFeedbackTone.success,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Login berhasil.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
  });
}
