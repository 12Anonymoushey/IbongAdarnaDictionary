import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dictionary/features/search/word_detail_screen.dart';

void main() {
  testWidgets('word flash card flips between word and reference details', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WordDetailScreen(
          word: {
            'id': 1,
            'term': 'Aatungal',
            'definition': 'Iiyak nang malakas.',
            'part_of_speech': 'Pandiwa',
            'synonyms': 'Iiyak, Hahagulgol',
            'antonyms': 'Tatawa',
            'sample_sentence': 'Aatungal sana ang prinsipe.',
            'kabanata': 15,
            'is_saved': 0,
          },
        ),
      ),
    );

    expect(find.text('Aatungal'), findsWidgets);
    expect(find.text('Pagbigkas'), findsOneWidget);
    expect(find.text('Kahulugan'), findsOneWidget);
    expect(find.text('Pandiwa'), findsOneWidget);
    expect(find.text('Iiyak nang malakas.'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(find.byTooltip('Pakinggan ang pagbigkas'), findsOneWidget);
    expect(find.byTooltip('Ibahagi ang salita'), findsOneWidget);
    expect(find.byTooltip('Itala ang salita'), findsOneWidget);
    final card = find.byKey(const ValueKey('word-flash-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byTooltip('Ibahagi ang salita')),
      findsNothing,
    );

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('Iiyak, Hahagulgol'), findsOneWidget);
    expect(find.text('Tatawa'), findsOneWidget);
    expect(find.text('Aatungal sana ang prinsipe.'), findsOneWidget);
    expect(find.text('Kasingkahulugan'), findsOneWidget);
    expect(find.text('Kasalungat'), findsOneWidget);
    expect(find.text('Halimbawa'), findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('Kahulugan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
