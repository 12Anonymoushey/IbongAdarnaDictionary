import 'dart:io';

import 'package:dictionary/data/database_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory documentsDirectory;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    documentsDirectory = await Directory.systemTemp.createTemp(
      'talaadarna_rewards_test_',
    );
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getTemporaryDirectory') {
            return documentsDirectory.path;
          }
          throw MissingPluginException('Unexpected method: ${call.method}');
        });
  });

  tearDownAll(() async {
    await (await DatabaseHelper.instance.database).close();
    await documentsDirectory.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  });

  test(
    'badges use learning streak and track the suggested milestones',
    () async {
      final database = DatabaseHelper.instance;
      final words = await database.getWords();
      expect(words, isNotEmpty);

      final firstWord = words.first;
      await database.setWordSaved(firstWord['id'] as int, true);
      expect(
        await database.recordWordDiscovery(firstWord['term'] as String),
        isTrue,
      );
      expect(
        await database.recordWordDiscovery(firstWord['term'] as String),
        isFalse,
      );

      await database.insertActivity(
        type: 'Badge test quiz',
        score: 5,
        maxScore: 5,
        details: '{"quizMode":"practice"}',
        isQuiz: true,
        isFirstTry: true,
      );

      final rewards = await database.getRewards(
        streakDays: 4,
        readingMinutes: 30,
      );
      Map<String, Object?> badge(String id) =>
          rewards.singleWhere((reward) => reward['id'] == id);

      expect(badge('streak_3')['unlocked_at'], isNotNull);
      expect(badge('streak_7')['current_value'], 4);
      expect(badge('saved_words_1')['unlocked_at'], isNotNull);
      expect(badge('discovered_words_25')['current_value'], 1);
      expect(badge('quizzes_1')['unlocked_at'], isNotNull);
      expect(badge('perfect_first_try_1')['unlocked_at'], isNotNull);
      expect(badge('reading_30')['unlocked_at'], isNotNull);
    },
  );
}
