import 'package:dictionary/features/kabanata/kabanata_data.dart';
import 'package:dictionary/widgets/kabanata_card_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'chapter cards keep equal square image frames on narrow screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GridView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.62,
              ),
              children: [
                for (final chapter in kabanataList.take(2))
                  Card(child: KabanataCardContent(kabanata: chapter)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final imageFrames = find.byType(AspectRatio);
      expect(imageFrames, findsNWidgets(2));
      for (final frame in imageFrames.evaluate()) {
        final size = tester.getSize(find.byWidget(frame.widget));
        expect(size.width, closeTo(size.height, 0.01));
      }

      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));
      expect(images[0].fit, BoxFit.cover);
      expect(images[0].alignment, Alignment.topCenter);
      expect(images[1].alignment, Alignment.center);
      expect(tester.takeException(), isNull);
    },
  );
}
