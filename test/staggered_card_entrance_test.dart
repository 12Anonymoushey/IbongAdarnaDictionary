import 'package:dictionary/widgets/staggered_card_entrance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('card animates in and out at its visibility thresholds', (
    tester,
  ) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 200,
            child: ListView(
              controller: scrollController,
              children: [
                const SizedBox(height: 190),
                const StaggeredCardEntrance(
                  index: 0,
                  child: SizedBox(
                    height: 100,
                    child: ColoredBox(color: Colors.blue),
                  ),
                ),
                const SizedBox(height: 400),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_cardOpacity(tester), 0);

    scrollController.jumpTo(16);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final entryOpacity = _cardOpacity(tester);
    expect(entryOpacity, greaterThan(0));
    expect(entryOpacity, lessThan(1));

    scrollController.jumpTo(275);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_cardOpacity(tester), lessThan(entryOpacity));
  });
}

double _cardOpacity(WidgetTester tester) {
  final fadeTransition = tester.widget<FadeTransition>(
    find.descendant(
      of: find.byType(StaggeredCardEntrance),
      matching: find.byType(FadeTransition),
    ),
  );
  return fadeTransition.opacity.value;
}
