import 'package:dictionary/widgets/step_by_step_tutorial.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tutorial coach marks advance, go back, and finish', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showStepByStepTutorial(
                context: context,
                title: 'Gabay sa Paraan ng Adarna',
                steps: const [
                  TutorialStep(
                    title: 'Buksan ang Paraan ng Adarna',
                    description: 'Pindutin ang sagisag ng ibon.',
                    icon: Icons.flutter_dash,
                  ),
                  TutorialStep(
                    title: 'Gamitin ang mga puso',
                    description: 'Gumagamit ng puso ang paghahanap.',
                    icon: Icons.favorite,
                  ),
                ],
              ),
              child: const Text('Simulan ang gabay'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Simulan ang gabay'));
    await tester.pumpAndSettle();
    expect(find.text('Buksan ang Paraan ng Adarna'), findsOneWidget);
    expect(find.text('1 sa 2'), findsOneWidget);

    await tester.tap(find.text('Susunod'));
    await tester.pumpAndSettle();
    expect(find.text('Gamitin ang mga puso'), findsOneWidget);
    expect(find.text('2 sa 2'), findsOneWidget);

    await tester.tap(find.text('Bumalik'));
    await tester.pumpAndSettle();
    expect(find.text('Buksan ang Paraan ng Adarna'), findsOneWidget);

    await tester.tap(find.text('Susunod'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tapos na'));
    await tester.pumpAndSettle();
    expect(find.text('Buksan ang Paraan ng Adarna'), findsNothing);
  });
}
