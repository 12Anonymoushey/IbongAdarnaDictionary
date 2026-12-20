import 'dart:io';

import 'package:dictionary/data/database_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory documentsDirectory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    documentsDirectory = await Directory.systemTemp.createTemp(
      'talaadarna_quiz_draft_test_',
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
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  test('updates only the selected saved quiz draft', () async {
    final database = DatabaseHelper.instance;
    final id = await database.saveQuizDraft(
      name: 'Lumang pagsusulit',
      mode: 'multipleChoice',
      source: 'freestyle',
      questions: '[{"prompt":"Lumang tanong","answer":"Adarna","options":["Adarna","Darna"]}]',
    );

    expect(
      await database.updateQuizDraft(
        id: id,
        name: 'Bagong pagsusulit',
        questions: '[{"prompt":"Bagong tanong","answer":"Ibong Adarna","options":["Ibong Adarna","Darna"]}]',
      ),
      1,
    );

    final draft = (await database.getQuizDrafts()).single;
    expect(draft['name'], 'Bagong pagsusulit');
    expect(draft['questions'], contains('Bagong tanong'));
    expect(draft['mode'], 'multipleChoice');
    expect(draft['source'], 'freestyle');
  });

  test('deletes a saved quiz draft and reports a missing draft', () async {
    final database = DatabaseHelper.instance;
    final id = await database.saveQuizDraft(
      name: 'Pagsusulit na buburahin',
      mode: 'identification',
      source: 'freestyle',
      questions: '[{"prompt":"Tanong","answer":"Sagot","options":[]}]',
    );

    expect(await database.deleteQuizDraft(id), 1);
    expect(await database.deleteQuizDraft(id), 0);
    expect(await database.getQuizDrafts(), isEmpty);
  });

  test(
    'editing a completed quiz locks Pilak for both quiz names permanently',
    () async {
      final database = DatabaseHelper.instance;
      const originalName = 'Pagsusulit bago i-edit';
      const editedName = 'Pagsusulit pagkatapos i-edit';
      final id = await database.insertActivity(
        type: originalName,
        score: 2,
        maxScore: 3,
        details: '{"quizMode":"identification","wordSource":"freestyle","questions":[]}',
        isQuiz: true,
      );

      expect(await database.isQuizPilakLocked(originalName), isFalse);
      expect(
        await database.updateQuizActivity(
          id: id,
          type: originalName,
          newType: editedName,
          details: '{"quizMode":"identification","wordSource":"freestyle","questions":[{"prompt":"Binagong tanong"}]}',
        ),
        1,
      );
      expect(await database.isQuizPilakLocked(originalName), isTrue);
      expect(await database.isQuizPilakLocked(editedName), isTrue);
      final editedActivity = (await database.getActivities()).singleWhere(
        (activity) => activity['id'] == id,
      );
      expect(editedActivity['type'], editedName);
      expect(editedActivity['details'], contains('Binagong tanong'));

      await database.deleteActivity(id);
      expect(await database.isQuizPilakLocked(originalName), isTrue);
      expect(await database.isQuizPilakLocked(editedName), isTrue);
    },
  );

  test('stores admin and user quiz origins for source filtering', () async {
    final database = DatabaseHelper.instance;
    final adminDraftId = await database.saveQuizDraft(
      name: 'Pagsusulit ng admin',
      mode: 'identification',
      source: 'freestyle',
      questions: '[{"prompt":"Tanong","answer":"Sagot","options":[]}]',
      quizOrigin: 'admin',
    );
    final userDraftId = await database.saveQuizDraft(
      name: 'Pagsusulit ng gumagamit',
      mode: 'identification',
      source: 'freestyle',
      questions: '[{"prompt":"Tanong","answer":"Sagot","options":[]}]',
    );
    final adminActivityId = await database.insertActivity(
      type: 'Kasaysayan ng admin',
      score: 1,
      maxScore: 1,
      details: '{"quizMode":"identification","wordSource":"freestyle","questions":[]}',
      isQuiz: true,
      quizOrigin: 'admin',
    );

    final drafts = await database.getQuizDrafts();
    expect(
      drafts.singleWhere((draft) => draft['id'] == adminDraftId)['quiz_origin'],
      'admin',
    );
    expect(
      drafts.singleWhere((draft) => draft['id'] == userDraftId)['quiz_origin'],
      'user',
    );
    final activity = (await database.getActivities()).singleWhere(
      (item) => item['id'] == adminActivityId,
    );
    expect(activity['quiz_origin'], 'admin');
  });

  test('creates delta-sync columns and announcements table', () async {
    final database = DatabaseHelper.instance;
    final db = await database.database;
    final wordColumns = (await db.rawQuery('PRAGMA table_info(words)'))
        .map((row) => row['name'])
        .toSet();
    final draftColumns = (await db.rawQuery('PRAGMA table_info(quiz_drafts)'))
        .map((row) => row['name'])
        .toSet();
    final announcementColumns = (await db.rawQuery(
      'PRAGMA table_info(announcements)',
    )).map((row) => row['name']).toSet();

    expect(
      wordColumns,
      containsAll([
        'image_url',
        'audio_url',
        'local_audio_path',
        'updated_at',
        'is_deleted',
      ]),
    );
    expect(draftColumns, containsAll(['updated_at', 'is_deleted']));
    expect(
      announcementColumns,
      containsAll([
        'id',
        'title',
        'body',
        'type',
        'created_at',
        'updated_at',
        'is_deleted',
      ]),
    );
  });
}
