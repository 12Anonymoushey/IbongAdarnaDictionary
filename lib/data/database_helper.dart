import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart' as http_io;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../firebase_options.dart';

class RemoteSyncStatus {
  const RemoteSyncStatus({
    required this.available,
    required this.remoteVersion,
    required this.localVersion,
    required this.summary,
    this.remoteUpdatedAt,
    this.errorCode,
  });

  final bool available;
  final int remoteVersion;
  final int localVersion;
  final String summary;
  final DateTime? remoteUpdatedAt;
  final String? errorCode;

  bool get isUnavailable => errorCode != null;
}

class RemoteSyncResult {
  const RemoteSyncResult({
    required this.changedRows,
    required this.version,
    required this.summary,
    this.announcementChangedRows = 0,
  });

  final int changedRows;
  final int version;
  final String summary;
  final int announcementChangedRows;
}

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const String _databaseName = 'dictionary.db';
  static const int _databaseVersion = 5;
  static const String _bundledWordsVersion = '2';
  Future<Database>? _databaseFuture;
  final List<String> _pendingRewardUnlocks = [];

  http.Client _createRestClient() {
    final securityContext = SecurityContext(withTrustedRoots: true);
    final httpClient = HttpClient(context: securityContext)
      ..connectionTimeout = const Duration(seconds: 15);
    return http_io.IOClient(httpClient);
  }

  Future<String> _windowsCurlRequest(Uri uri, {String? jsonBody}) async {
    final curlPath = Platform.operatingSystem == 'windows'
        ? r'C:\Windows\System32\curl.exe'
        : 'curl.exe';
    final result = await Process.run(curlPath, [
      '--silent',
      '--show-error',
      '--fail-with-body',
      '--location',
      '--ssl-no-revoke',
      '--connect-timeout',
      '15',
      '--max-time',
      '30',
      '--request',
      jsonBody == null ? 'GET' : 'POST',
      '--url',
      uri.toString(),
      if (jsonBody != null) ...[
        '--header',
        'Content-Type: application/json',
        '--data-binary',
        jsonBody,
      ],
    ], runInShell: false);
    if (result.exitCode != 0) {
      throw HttpException(
        'Hindi ma-konekta sa Firestore: ${result.stderr}',
        uri: uri,
      );
    }
    return result.stdout as String;
  }

  Future<void> _windowsCurlDownload(
    Uri uri,
    File destination, {
    String fileLabel = 'file',
  }) async {
    final curlPath = Platform.operatingSystem == 'windows'
        ? r'C:\Windows\System32\curl.exe'
        : 'curl.exe';
    final result = await Process.run(curlPath, [
      '--silent',
      '--show-error',
      '--fail-with-body',
      '--location',
      '--ssl-no-revoke',
      '--connect-timeout',
      '15',
      '--max-time',
      '30',
      '--request',
      'GET',
      '--url',
      uri.toString(),
      '--output',
      destination.path,
    ], runInShell: false);
    if (result.exitCode != 0) {
      throw HttpException(
        'Hindi ma-download ang $fileLabel: ${result.stderr}',
        uri: uri,
      );
    }
  }

  Future<String> _restGet(Uri uri) async {
    if (Platform.operatingSystem == 'windows') {
      return _windowsCurlRequest(uri);
    }
    final client = _createRestClient();
    try {
      final response = await client.get(uri);
      if (response.statusCode != 200) {
        throw HttpException(
          'Hindi ma-check ang sync (${response.statusCode}).',
          uri: uri,
        );
      }
      return response.body;
    } on HandshakeException {
      return _windowsCurlRequest(uri);
    } finally {
      client.close();
    }
  }

  Future<String> _restPost(Uri uri, String jsonBody) async {
    if (Platform.operatingSystem == 'windows') {
      return _windowsCurlRequest(uri, jsonBody: jsonBody);
    }
    final client = _createRestClient();
    try {
      final response = await client.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonBody,
      );
      if (response.statusCode != 200) {
        throw HttpException(
          'Hindi ma-load ang Firestore (${response.statusCode}).',
          uri: uri,
        );
      }
      return response.body;
    } on HandshakeException {
      return _windowsCurlRequest(uri, jsonBody: jsonBody);
    } finally {
      client.close();
    }
  }

  Future<Database> get database => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    if (kIsWeb) {
      if (!await databaseFactory.databaseExists(_databaseName)) {
        final bundledDatabase = await rootBundle.load('assets/dictionary.db');
        await databaseFactory.writeDatabaseBytes(
          _databaseName,
          bundledDatabase.buffer.asUint8List(
            bundledDatabase.offsetInBytes,
            bundledDatabase.lengthInBytes,
          ),
        );
      }

      return openDatabase(
        _databaseName,
        version: _databaseVersion,
        onCreate: (db, version) => _createSchema(db),
        onUpgrade: (db, oldVersion, newVersion) => _ensureSchema(db),
        onOpen: _ensureSchema,
      );
    }

    final directory = await getApplicationDocumentsDirectory();
    final databasePath = join(directory.path, _databaseName);
    final databaseFile = File(databasePath);

    if (!await databaseFile.exists()) {
      await databaseFile.parent.create(recursive: true);
      final bundledDatabase = await rootBundle.load('assets/dictionary.db');
      await databaseFile.writeAsBytes(
        bundledDatabase.buffer.asUint8List(
          bundledDatabase.offsetInBytes,
          bundledDatabase.lengthInBytes,
        ),
        flush: true,
      );
    }

    return openDatabase(
      databasePath,
      version: _databaseVersion,
      onCreate: (db, version) => _createSchema(db),
      onUpgrade: (db, oldVersion, newVersion) => _ensureSchema(db),
      onOpen: _ensureSchema,
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS words (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        term TEXT NOT NULL,
        definition TEXT NOT NULL,
        kabanata INTEGER,
        part_of_speech TEXT,
        synonyms TEXT,
        antonyms TEXT,
        sample_sentence TEXT,
        image_path TEXT,
        image_url TEXT,
        audio_url TEXT,
        local_audio_path TEXT,
        is_saved INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        score INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        details TEXT NOT NULL DEFAULT '',
        max_score INTEGER NOT NULL DEFAULT 100,
        is_quiz INTEGER NOT NULL DEFAULT 0,
        is_first_try INTEGER NOT NULL DEFAULT 0,
        quiz_origin TEXT NOT NULL DEFAULT 'user',
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await _createSupportingTables(db);
  }

  Future<void> _ensureSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS words (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        term TEXT NOT NULL,
        definition TEXT NOT NULL,
        kabanata INTEGER,
        part_of_speech TEXT,
        synonyms TEXT,
        antonyms TEXT,
        sample_sentence TEXT,
        image_path TEXT,
        image_url TEXT,
        audio_url TEXT,
        local_audio_path TEXT,
        is_saved INTEGER NOT NULL DEFAULT 0
      )
    ''');
    final wordColumns = await db.rawQuery('PRAGMA table_info(words)');
    final existingWordColumns = wordColumns
        .map((row) => row['name'] as String)
        .toSet();
    final wordAdditions = <String, String>{
      'kabanata': 'INTEGER',
      'part_of_speech': 'TEXT',
      'synonyms': 'TEXT',
      'antonyms': 'TEXT',
      'sample_sentence': 'TEXT',
      'image_path': 'TEXT',
      'image_url': 'TEXT',
      'audio_url': 'TEXT',
      'local_audio_path': 'TEXT',
      'is_saved': 'INTEGER NOT NULL DEFAULT 0',
      'updated_at': 'TEXT',
      'is_deleted': 'INTEGER NOT NULL DEFAULT 0',
    };
    for (final entry in wordAdditions.entries) {
      if (!existingWordColumns.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE words ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        score INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        details TEXT NOT NULL DEFAULT '',
        max_score INTEGER NOT NULL DEFAULT 100,
        is_quiz INTEGER NOT NULL DEFAULT 0,
        is_first_try INTEGER NOT NULL DEFAULT 0,
        quiz_origin TEXT NOT NULL DEFAULT 'user',
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    final columns = await db.rawQuery('PRAGMA table_info(activities)');
    final existingColumns = columns.map((row) => row['name'] as String).toSet();
    final additions = <String, String>{
      'details': "TEXT NOT NULL DEFAULT ''",
      'max_score': 'INTEGER NOT NULL DEFAULT 100',
      'is_quiz': 'INTEGER NOT NULL DEFAULT 0',
      'is_first_try': 'INTEGER NOT NULL DEFAULT 0',
      'quiz_origin': "TEXT NOT NULL DEFAULT 'user'",
      'created_at': 'TEXT',
      'updated_at': 'TEXT',
    };
    var needsQuizBackfill = false;
    for (final entry in additions.entries) {
      if (!existingColumns.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE activities ADD COLUMN ${entry.key} ${entry.value}',
        );
        if (entry.key == 'is_quiz' || entry.key == 'is_first_try') {
          needsQuizBackfill = true;
        }
      }
    }
    if (needsQuizBackfill) {
      await db.execute('''UPDATE activities SET is_quiz = 1
           WHERE details LIKE '%"quizMode"%' ''');
      final firstQuizRows = await db.rawQuery('''SELECT MIN(id) AS first_id
           FROM activities
           WHERE is_quiz = 1
           GROUP BY type''');
      final batch = db.batch();
      for (final row in firstQuizRows) {
        batch.update(
          'activities',
          {'is_first_try': 1},
          where: 'id = ?',
          whereArgs: [row['first_id']],
        );
      }
      await batch.commit(noResult: true);
    }
    await _createSupportingTables(db);
  }

  Future<void> _createSupportingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reward_definitions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        metric TEXT NOT NULL,
        threshold INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_rewards (
        reward_id TEXT PRIMARY KEY,
        unlocked_at TEXT NOT NULL,
        FOREIGN KEY (reward_id) REFERENCES reward_definitions(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS word_discoveries (
        term TEXT PRIMARY KEY,
        discovered_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quiz_drafts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        mode TEXT NOT NULL,
        source TEXT NOT NULL,
        kabanata_number INTEGER,
        questions TEXT NOT NULL,
        quiz_origin TEXT NOT NULL DEFAULT 'user',
        created_at TEXT NOT NULL,
        updated_at TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    final draftColumns = await db.rawQuery('PRAGMA table_info(quiz_drafts)');
    final existingDraftColumns = draftColumns
        .map((row) => row['name'] as String)
        .toSet();
    const draftAdditions = <String, String>{
      'quiz_origin': "TEXT NOT NULL DEFAULT 'user'",
      'updated_at': 'TEXT',
      'is_deleted': 'INTEGER NOT NULL DEFAULT 0',
    };
    for (final entry in draftAdditions.entries) {
      if (!existingDraftColumns.contains(entry.key)) {
        await db.execute(
          'ALTER TABLE quiz_drafts ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS announcements (
        id INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        type TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chapters (
        number INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        image_url TEXT,
        image_path TEXT,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quiz_pilak_locks (
        quiz_name TEXT PRIMARY KEY,
        locked_at TEXT NOT NULL
      )
    ''');
    final batch = db.batch();
    for (final reward in _rewardDefinitions) {
      batch.insert(
        'reward_definitions',
        reward,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      batch.update(
        'reward_definitions',
        reward,
        where: 'id = ?',
        whereArgs: [reward['id']],
      );
    }
    batch.insert('app_settings', {
      'setting_key': 'speak_word_of_day',
      'setting_value': '0',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    batch.insert('app_settings', {
      'setting_key': 'bundled_words_version',
      'setting_value': '0',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    batch.insert('app_settings', {
      'setting_key': 'sync_local_version',
      'setting_value': '0',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    batch.insert('app_settings', {
      'setting_key': 'sync_last_synced_at',
      'setting_value': '',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    await batch.commit(noResult: true);
    await _syncBundledWords(db);
  }

  Future<void> _syncBundledWords(Database db) async {
    final syncState = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['bundled_words_version'],
      limit: 1,
    );
    if (syncState.isNotEmpty &&
        syncState.first['setting_value'] == _bundledWordsVersion) {
      return;
    }

    final bundledBytes = await rootBundle.load('assets/dictionary.db');
    final seedPath = 'dictionary_seed_sync_$_bundledWordsVersion.db';
    File? bundledFile;
    if (kIsWeb) {
      if (await databaseFactory.databaseExists(seedPath)) {
        await databaseFactory.deleteDatabase(seedPath);
      }
      await databaseFactory.writeDatabaseBytes(
        seedPath,
        bundledBytes.buffer.asUint8List(
          bundledBytes.offsetInBytes,
          bundledBytes.lengthInBytes,
        ),
      );
    } else {
      final temporaryDirectory = await getTemporaryDirectory();
      bundledFile = File(join(temporaryDirectory.path, seedPath));
      await bundledFile.writeAsBytes(
        bundledBytes.buffer.asUint8List(
          bundledBytes.offsetInBytes,
          bundledBytes.lengthInBytes,
        ),
        flush: true,
      );
    }

    Database? bundledDatabase;
    try {
      bundledDatabase = await openDatabase(
        bundledFile?.path ?? seedPath,
        readOnly: true,
      );
      final bundledColumns = (await bundledDatabase.rawQuery(
        'PRAGMA table_info(words)',
      )).map((row) => row['name'] as String).toSet();
      const importedColumns = [
        'term',
        'definition',
        'kabanata',
        'part_of_speech',
        'synonyms',
        'antonyms',
        'sample_sentence',
        'image_path',
      ];
      final selectedColumns = importedColumns
          .where(bundledColumns.contains)
          .toList();
      final bundledWords = await bundledDatabase.query(
        'words',
        columns: selectedColumns,
      );

      await db.transaction((transaction) async {
        final existingWords = await transaction.query(
          'words',
          columns: [
            'term',
            'kabanata',
            'part_of_speech',
            'synonyms',
            'antonyms',
            'sample_sentence',
          ],
        );
        final existingByTerm = {
          for (final word in existingWords)
            _normalizeWordTerm(word['term'] as String): word,
        };

        for (final word in bundledWords) {
          final term = word['term'] as String;
          final normalizedTerm = _normalizeWordTerm(term);
          final existingWord = existingByTerm[normalizedTerm];
          if (existingWord != null) {
            final metadata = <String, Object?>{};
            for (final column in importedColumns.skip(2).take(5)) {
              final currentValue = existingWord[column];
              final bundledValue = word[column];
              if ((currentValue == null ||
                      currentValue.toString().trim().isEmpty) &&
                  bundledValue != null &&
                  bundledValue.toString().trim().isNotEmpty) {
                metadata[column] = bundledValue;
              }
            }
            if (metadata.isNotEmpty) {
              await transaction.update(
                'words',
                metadata,
                where: 'term = ?',
                whereArgs: [existingWord['term']],
              );
            }
            continue;
          }
          await transaction.insert('words', {
            for (final column in selectedColumns) column: word[column],
            'is_saved': 0,
          });
          existingByTerm[normalizedTerm] = word;
        }

        await transaction.update(
          'app_settings',
          {'setting_value': _bundledWordsVersion},
          where: 'setting_key = ?',
          whereArgs: ['bundled_words_version'],
        );
      });
    } finally {
      await bundledDatabase?.close();
      if (kIsWeb) {
        if (await databaseFactory.databaseExists(seedPath)) {
          await databaseFactory.deleteDatabase(seedPath);
        }
      } else if (await bundledFile!.exists()) {
        await bundledFile.delete();
      }
    }
  }

  String _normalizeWordTerm(String term) =>
      term.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  static const List<Map<String, Object>> _rewardDefinitions = [
    {
      'id': 'streak_1',
      'title': 'Unang Alab',
      'description': 'Buksan ang TalaAdarna sa isang araw.',
      'metric': 'streak',
      'threshold': 1,
    },
    {
      'id': 'streak_3',
      'title': 'Tatlong Araw na Tuluy-tuloy',
      'description': 'Buksan ang TalaAdarna nang tatlong araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 3,
    },
    {
      'id': 'streak_7',
      'title': 'Iskolar ng Sanlinggo',
      'description': 'Buksan ang TalaAdarna nang pitong araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 7,
    },
    {
      'id': 'streak_14',
      'title': 'Apoy na Matatag',
      'description': 'Buksan ang TalaAdarna nang 14 na araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 14,
    },
    {
      'id': 'streak_30',
      'title': 'Iskolar ng Adarna',
      'description': 'Buksan ang TalaAdarna nang 30 araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 30,
    },
    {
      'id': 'streak_60',
      'title': 'Alab ng Dalawang Buwan',
      'description': 'Buksan ang TalaAdarna nang 60 araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 60,
    },
    {
      'id': 'streak_100',
      'title': 'Apoy na Di-mapaparam',
      'description': 'Buksan ang TalaAdarna nang 100 araw na magkakasunod.',
      'metric': 'streak',
      'threshold': 100,
    },
    {
      'id': 'saved_words_1',
      'title': 'Unang Salita',
      'description': 'Mag-ipon ng unang salita sa iyong talaan.',
      'metric': 'saved_words',
      'threshold': 1,
    },
    {
      'id': 'saved_words_10',
      'title': 'Tagapagtipon ng Salita',
      'description': 'Mag-ipon ng 10 salita sa iyong talaan.',
      'metric': 'saved_words',
      'threshold': 10,
    },
    {
      'id': 'saved_words_50',
      'title': 'Baul ng mga Salita',
      'description': 'Mag-ipon ng 50 salita sa iyong talaan.',
      'metric': 'saved_words',
      'threshold': 50,
    },
    {
      'id': 'saved_words_100',
      'title': 'Bantay ng Bokabularyo',
      'description': 'Mag-ipon ng 100 salita sa iyong talaan.',
      'metric': 'saved_words',
      'threshold': 100,
    },
    {
      'id': 'discovered_words_25',
      'title': 'Manlalakbay ng mga Salita',
      'description': 'Buksan ang detalye ng 25 natatanging salita.',
      'metric': 'discovered_words',
      'threshold': 25,
    },
    {
      'id': 'discovered_words_100',
      'title': 'Dalubhasa sa Pagtuklas',
      'description': 'Buksan ang detalye ng 100 natatanging salita.',
      'metric': 'discovered_words',
      'threshold': 100,
    },
    {
      'id': 'quizzes_1',
      'title': 'Unang Pagsubok',
      'description': 'Kumpletuhin ang unang pagsusulit.',
      'metric': 'quiz_count',
      'threshold': 1,
    },
    {
      'id': 'quizzes_10',
      'title': 'Masigasig na Iskolar',
      'description': 'Kumpletuhin ang 10 pagsusulit.',
      'metric': 'quiz_count',
      'threshold': 10,
    },
    {
      'id': 'quizzes_50',
      'title': 'Dalubhasa sa Pagsusulit',
      'description': 'Kumpletuhin ang 50 pagsusulit.',
      'metric': 'quiz_count',
      'threshold': 50,
    },
    {
      'id': 'perfect_first_try_1',
      'title': 'Perpektong Unang Sagot',
      'description':
          'Makakuha ng perpektong iskor sa unang pagsubok sa isang pagsusulit.',
      'metric': 'perfect_first_try',
      'threshold': 1,
    },
    {
      'id': 'reading_30',
      'title': 'Matiyagang Mambabasa',
      'description':
          'Magbasa ng mga detalye ng salita nang 30 minuto sa kabuuan.',
      'metric': 'reading_minutes',
      'threshold': 30,
    },
    {
      'id': 'reading_300',
      'title': 'Tagapag-ingat ng mga Salita',
      'description': 'Magbasa ng mga detalye ng salita nang 5 oras sa kabuuan.',
      'metric': 'reading_minutes',
      'threshold': 300,
    },
    {
      'id': 'activities_10',
      'title': 'Masigasig sa mga Gawain',
      'description': 'Kumpletuhin ang sampung gawain.',
      'metric': 'activity_count',
      'threshold': 10,
    },
    {
      'id': 'score_1000',
      'title': 'Masikap na Mag-aaral',
      'description': 'Makakuha ng 1,000 puntos sa mga gawain.',
      'metric': 'total_score',
      'threshold': 1000,
    },
    {
      'id': 'score_5000',
      'title': 'Iskolar na Masikap',
      'description': 'Makakuha ng 5,000 puntos sa mga gawain.',
      'metric': 'total_score',
      'threshold': 5000,
    },
    {
      'id': 'score_10000',
      'title': 'Alamat ng mga Puntos',
      'description': 'Makakuha ng 10,000 puntos sa mga gawain.',
      'metric': 'total_score',
      'threshold': 10000,
    },
  ];

  Future<List<Map<String, Object?>>> getWords([String query = '']) async {
    final db = await database;
    if (query.trim().isEmpty) {
      return db.query(
        'words',
        where: 'is_deleted = 0',
        orderBy: 'term COLLATE NOCASE',
      );
    }
    final escapedQuery = query
        .trim()
        .replaceAll('\\', '\\\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final pattern = '%$escapedQuery%';
    return db.query(
      'words',
      where: "is_deleted = 0 AND (term LIKE ? ESCAPE '\\' OR definition LIKE ? ESCAPE '\\')",
      whereArgs: [pattern, pattern],
      orderBy: 'term COLLATE NOCASE',
    );
  }

  Future<List<Map<String, Object?>>> getWordsByKabanata(
    int kabanata, [
    String query = '',
  ]) async {
    final db = await database;
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return db.query(
        'words',
        where: 'is_deleted = 0 AND kabanata = ?',
        whereArgs: [kabanata],
        orderBy: 'term COLLATE NOCASE',
      );
    }
    final escapedQuery = trimmedQuery
        .replaceAll('\\', '\\\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final pattern = '%$escapedQuery%';
    return db.query(
      'words',
      where: "is_deleted = 0 AND kabanata = ? AND (term LIKE ? ESCAPE '\\' OR definition LIKE ? ESCAPE '\\')",
      whereArgs: [kabanata, pattern, pattern],
      orderBy: 'term COLLATE NOCASE',
    );
  }

  Future<Map<String, List<Object>>> getWordFilterOptions() async {
    final db = await database;
    final kabanataRows = await db.rawQuery(
      'SELECT DISTINCT kabanata FROM words '
      'WHERE is_deleted = 0 AND kabanata IS NOT NULL ORDER BY kabanata',
    );
    final partOfSpeechRows = await db.rawQuery(
      "SELECT DISTINCT part_of_speech FROM words "
      "WHERE is_deleted = 0 AND part_of_speech IS NOT NULL "
      "AND TRIM(part_of_speech) != '' "
      'ORDER BY part_of_speech COLLATE NOCASE',
    );
    return {
      'kabanata': [for (final row in kabanataRows) row['kabanata'] as Object],
      'part_of_speech': [
        for (final row in partOfSpeechRows) row['part_of_speech'] as Object,
      ],
    };
  }

  Future<List<Map<String, Object?>>> getFilteredWords({
    String query = '',
    int? kabanata,
    String? partOfSpeech,
  }) async {
    final db = await database;
    final conditions = <String>[];
    final arguments = <Object?>[];
    conditions.add('is_deleted = 0');
    if (kabanata != null) {
      conditions.add('kabanata = ?');
      arguments.add(kabanata);
    }
    if (partOfSpeech != null && partOfSpeech.isNotEmpty) {
      conditions.add('part_of_speech = ?');
      arguments.add(partOfSpeech);
    }
    final trimmedQuery = query.trim();
    if (trimmedQuery.isNotEmpty) {
      final escapedQuery = trimmedQuery
          .replaceAll('\\', '\\\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final pattern = '%$escapedQuery%';
      conditions.add(
        "(term LIKE ? ESCAPE '\\' OR definition LIKE ? ESCAPE '\\')",
      );
      arguments
        ..add(pattern)
        ..add(pattern);
    }
    return db.query(
      'words',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: arguments.isEmpty ? null : arguments,
      orderBy: 'term COLLATE NOCASE',
    );
  }

  Future<Map<String, Object?>?> getWordOfTheDay() async {
    final db = await database;
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM words WHERE is_deleted = 0',
    );
    final count = Sqflite.firstIntValue(countResult) ?? 0;
    if (count == 0) return null;

    final today = DateTime.now();
    final dayNumber = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(2024, 1, 1)).inDays;
    final dayOffset = ((dayNumber % count) + count) % count;
    final rows = await db.query(
      'words',
      where: 'is_deleted = 0',
      orderBy: 'id',
      limit: 1,
      offset: dayOffset,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> setWordSaved(int id, bool saved) async {
    final db = await database;
    final updated = await db.update(
      'words',
      {'is_saved': saved ? 1 : 0},
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
    );
    if (updated > 0) await _refreshRewards(db);
  }

  Future<bool> recordWordDiscovery(String term) async {
    final normalizedTerm = _normalizeWordTerm(term);
    if (normalizedTerm.isEmpty) {
      throw ArgumentError.value(term, 'term', 'Hindi maaaring walang laman.');
    }
    final db = await database;
    final isNew = await db.transaction<bool>((transaction) async {
      final existing = await transaction.query(
        'word_discoveries',
        columns: ['term'],
        where: 'term = ?',
        whereArgs: [normalizedTerm],
        limit: 1,
      );
      if (existing.isNotEmpty) return false;
      await transaction.insert('word_discoveries', {
        'term': normalizedTerm,
        'discovered_at': DateTime.now().toIso8601String(),
      });
      return true;
    });
    await _refreshRewards(db);
    return isNew;
  }

  Future<List<Map<String, Object?>>> getSavedWords() async {
    final db = await database;
    return db.query(
      'words',
      where: 'is_deleted = 0 AND is_saved = 1',
      orderBy: 'term COLLATE NOCASE',
    );
  }

  Future<int> insertActivity({
    required String type,
    required int score,
    required int maxScore,
    required String details,
    DateTime? date,
    bool isQuiz = false,
    bool isFirstTry = false,
    String quizOrigin = 'user',
  }) async {
    final db = await database;
    final now = DateTime.now();
    final activityId = await db.insert('activities', {
      'type': type.trim(),
      'score': score,
      'max_score': maxScore,
      'details': details.trim(),
      'date': (date ?? now).toIso8601String(),
      'is_quiz': isQuiz ? 1 : 0,
      'is_first_try': isFirstTry ? 1 : 0,
      'quiz_origin': quizOrigin.trim(),
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    await _refreshRewards(db);
    return activityId;
  }

  Future<int> updateActivity({
    required int id,
    required String type,
    required int score,
    required int maxScore,
    required String details,
    DateTime? date,
  }) async {
    final db = await database;
    final result = await db.update(
      'activities',
      {
        'type': type.trim(),
        'score': score,
        'max_score': maxScore,
        'details': details.trim(),
        'date': (date ?? DateTime.now()).toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _refreshRewards(db);
    return result;
  }

  Future<int> updateQuizActivity({
    required int id,
    required String type,
    required String details,
    String? newType,
  }) async {
    final db = await database;
    final updatedType = newType?.trim() ?? type.trim();
    final result = await db.transaction((transaction) async {
      final result = await transaction.update(
        'activities',
        {
          'type': updatedType,
          'details': details.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ? AND type = ?',
        whereArgs: [id, type.trim()],
      );
      if (result > 0) {
        for (final quizName in {type.trim(), updatedType}) {
          await transaction.insert('quiz_pilak_locks', {
            'quiz_name': quizName,
            'locked_at': DateTime.now().toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
      return result;
    });
    if (result > 0) await _refreshRewards(db);
    return result;
  }

  Future<bool> isQuizPilakLocked(String quizName) async {
    final db = await database;
    final rows = await db.query(
      'quiz_pilak_locks',
      columns: ['quiz_name'],
      where: 'quiz_name = ?',
      whereArgs: [quizName.trim()],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> deleteActivity(int id) async {
    final db = await database;
    final result = await db.delete(
      'activities',
      where: 'id = ?',
      whereArgs: [id],
    );
    await _refreshRewards(db);
    return result;
  }

  Future<List<Map<String, Object?>>> getActivities() async {
    final db = await database;
    return db.query('activities', orderBy: 'date DESC, id DESC');
  }

  Future<int> countActivityAttempts(String type, {DateTime? since}) async {
    final db = await database;
    final result = since == null
        ? await db.rawQuery(
            'SELECT COUNT(*) AS count FROM activities '
            'WHERE type = ? AND is_quiz = 1',
            [type],
          )
        : await db.rawQuery(
            'SELECT COUNT(*) AS count FROM activities '
            'WHERE type = ? AND is_quiz = 1 AND date >= ?',
            [type, since.toIso8601String()],
          );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> saveQuizDraft({
    required String name,
    required String mode,
    required String source,
    required String questions,
    int? kabanataNumber,
    String quizOrigin = 'user',
  }) async {
    final db = await database;
    return db.insert('quiz_drafts', {
      'name': name.trim(),
      'mode': mode,
      'source': source,
      'kabanata_number': kabanataNumber,
      'questions': questions,
      'quiz_origin': quizOrigin.trim(),
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'is_deleted': 0,
    });
  }

  Future<int> updateQuizDraft({
    required int id,
    required String name,
    required String questions,
  }) async {
    final db = await database;
    return db.update(
      'quiz_drafts',
      {
        'name': name.trim(),
        'questions': questions,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, Object?>>> getQuizDrafts() async {
    final db = await database;
    return db.query(
      'quiz_drafts',
      where: 'is_deleted = 0',
      orderBy: 'created_at DESC, id DESC',
    );
  }

  Future<int> deleteQuizDraft(int id) async {
    final db = await database;
    return db.delete('quiz_drafts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> getAnnouncements() async {
    final db = await database;
    return db.query(
      'announcements',
      where: 'is_deleted = 0',
      orderBy: 'created_at DESC, id DESC',
    );
  }

  Future<List<Map<String, Object?>>> getChapters() async {
    final db = await database;
    return db.query('chapters', where: 'is_deleted = 0', orderBy: 'number');
  }

  Future<RemoteSyncStatus> checkRemoteSync() async {
    final isWindows = Platform.operatingSystem == 'windows';
    if (!kIsWeb &&
        !(Platform.isAndroid ||
            Platform.isIOS ||
            Platform.isMacOS ||
            isWindows ||
            Platform.isLinux)) {
      return const RemoteSyncStatus(
        available: false,
        remoteVersion: 0,
        localVersion: 0,
        summary: '',
        errorCode: 'unsupported-platform',
      );
    }

    Future<RemoteSyncStatus> checkRemoteSyncRest() async {
      final localVersion = await _getSyncLocalVersion();
      final uri = Uri.https(
        'firestore.googleapis.com',
        '/v1/projects/talaadarna-admin/databases/(default)/documents/'
            'app_meta/sync_state',
        {'key': DefaultFirebaseOptions.currentPlatform.apiKey},
      );
      try {
        final body = await _restGet(uri);
        final decoded = jsonDecode(body);
        if (decoded is! Map) {
          throw const FormatException('Di-wasto ang sync metadata.');
        }
        final fields = decoded['fields'];
        if (fields is! Map) {
          throw const FormatException('Walang fields sa sync metadata.');
        }
        final remoteVersion =
            _firestoreRestValue(fields['version']) as int? ?? 0;
        final remoteUpdatedAt =
            _firestoreRestValue(fields['updated_at']) as String?;
        final summary =
            (_firestoreRestValue(fields['summary']) as String?)?.trim() ?? '';
        final remoteTime = remoteUpdatedAt == null
            ? null
            : DateTime.tryParse(remoteUpdatedAt)?.toUtc();
        return RemoteSyncStatus(
          available: remoteVersion > localVersion,
          remoteVersion: remoteVersion,
          localVersion: localVersion,
          summary: summary,
          remoteUpdatedAt: remoteTime,
        );
      } on http.ClientException catch (_) {
        return RemoteSyncStatus(
          available: false,
          remoteVersion: 0,
          localVersion: localVersion,
          summary: '',
          errorCode: 'network-request-failed',
        );
      } on SocketException catch (_) {
        return RemoteSyncStatus(
          available: false,
          remoteVersion: 0,
          localVersion: localVersion,
          summary: '',
          errorCode: 'network-request-failed',
        );
      } on HttpException catch (_) {
        return RemoteSyncStatus(
          available: false,
          remoteVersion: 0,
          localVersion: localVersion,
          summary: '',
          errorCode: 'unavailable',
        );
      } on FormatException catch (_) {
        return RemoteSyncStatus(
          available: false,
          remoteVersion: 0,
          localVersion: localVersion,
          summary: '',
          errorCode: 'invalid-response',
        );
      }
    }

    if (!kIsWeb &&
        (Platform.operatingSystem == 'windows' || Platform.isLinux)) {
      return checkRemoteSyncRest();
    }

    final localVersion = await _getSyncLocalVersion();
    try {
      final snapshot = await FirebaseFirestore.instance
          .doc('app_meta/sync_state')
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      final remoteVersion = (data?['version'] as num?)?.toInt() ?? 0;
      final remoteUpdatedAt = data?['updated_at'];
      final remoteTime = remoteUpdatedAt is Timestamp
          ? remoteUpdatedAt.toDate().toUtc()
          : null;
      final summary = (data?['summary'] as String?)?.trim() ?? '';
      return RemoteSyncStatus(
        available: remoteVersion > localVersion,
        remoteVersion: remoteVersion,
        localVersion: localVersion,
        summary: summary,
        remoteUpdatedAt: remoteTime,
      );
    } on FirebaseException catch (error) {
      return RemoteSyncStatus(
        available: false,
        remoteVersion: 0,
        localVersion: localVersion,
        summary: '',
        errorCode: error.code,
      );
    }
  }

  Future<RemoteSyncResult> syncRemoteChanges() async {
    final status = await checkRemoteSync();
    if (status.errorCode != null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: status.errorCode!,
        message: 'Hindi ma-check ang remote sync.',
      );
    }
    if (!status.available) {
      return RemoteSyncResult(
        changedRows: 0,
        version: status.localVersion,
        summary: 'Walang bagong update.',
        announcementChangedRows: 0,
      );
    }
    final remoteUpdatedAt = status.remoteUpdatedAt;
    if (remoteUpdatedAt == null) {
      throw StateError('Walang updated_at sa app_meta/sync_state.');
    }

    final lastSyncedAt = await _getSyncLastSyncedAt();
    final results = await Future.wait([
      _loadRemoteDelta('words', lastSyncedAt),
      _loadRemoteDelta('quizzes', lastSyncedAt),
      _loadRemoteDelta('announcements', lastSyncedAt),
      _loadRemoteDelta('chapters', lastSyncedAt),
    ]);
    final wordRows = results[0];
    final quizRows = results[1];
    final announcementRows = results[2];
    final chapterRows = results[3];
    final downloadedImages = await _downloadNewWordImages(wordRows);
    final downloadedAudio = await _downloadNewWordAudio(wordRows);
    final downloadedChapterImages = await _downloadChapterImages(chapterRows);

    final db = await database;
    var changedRows = 0;
    var announcementChangedRows = 0;
    await db.transaction((transaction) async {
      for (final row in wordRows) {
        changedRows += await _applyRemoteWord(
          transaction,
          row,
          downloadedImages,
          downloadedAudio,
        );
      }
      for (final row in quizRows) {
        changedRows += await _applyRemoteQuiz(transaction, row);
      }
      for (final row in announcementRows) {
        final applied = await _applyRemoteAnnouncement(transaction, row);
        changedRows += applied;
        announcementChangedRows += applied;
      }
      for (final row in chapterRows) {
        changedRows += await _applyRemoteChapter(
          transaction,
          row,
          downloadedChapterImages,
        );
      }
      await _setSyncSettings(
        transaction,
        version: status.remoteVersion,
        lastSyncedAt: remoteUpdatedAt,
      );
    });

    return RemoteSyncResult(
      changedRows: changedRows,
      version: status.remoteVersion,
      summary: status.summary.isEmpty
          ? 'Na-sync ang mga bagong update.'
          : status.summary,
      announcementChangedRows: announcementChangedRows,
    );
  }

  Future<int> _getSyncLocalVersion() async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['sync_local_version'],
      limit: 1,
    );
    final value = rows.isEmpty ? null : rows.first['setting_value'] as String?;
    return int.tryParse(value ?? '') ?? 0;
  }

  Future<DateTime> _getSyncLastSyncedAt() async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['sync_last_synced_at'],
      limit: 1,
    );
    final value = rows.isEmpty ? null : rows.first['setting_value'] as String?;
    final parsed = value == null || value.isEmpty
        ? null
        : DateTime.tryParse(value)?.toUtc();
    return parsed ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  Future<void> _setSyncSettings(
    Transaction transaction, {
    required int version,
    required DateTime lastSyncedAt,
  }) async {
    await transaction.insert('app_settings', {
      'setting_key': 'sync_local_version',
      'setting_value': version.toString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await transaction.insert('app_settings', {
      'setting_key': 'sync_last_synced_at',
      'setting_value': lastSyncedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> _loadRemoteDelta(
    String collectionName,
    DateTime lastSyncedAt,
  ) async {
    if (!kIsWeb &&
        (Platform.operatingSystem == 'windows' || Platform.isLinux)) {
      return _loadRemoteDeltaRest(collectionName, lastSyncedAt);
    }
    final snapshot = await FirebaseFirestore.instance
        .collection(collectionName)
        .where('updated_at', isGreaterThan: Timestamp.fromDate(lastSyncedAt))
        .orderBy('updated_at')
        .get(const GetOptions(source: Source.server));
    return snapshot.docs
        .map(
          (document) => <String, Object?>{
            'firestore_id': document.id,
            ...Map<String, Object?>.from(document.data()),
          },
        )
        .toList();
  }

  Future<List<Map<String, Object?>>> _loadRemoteDeltaRest(
    String collectionName,
    DateTime lastSyncedAt,
  ) async {
    final uri = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/talaadarna-admin/databases/(default)/documents:runQuery',
      {'key': DefaultFirebaseOptions.currentPlatform.apiKey},
    );
    final requestBody = jsonEncode({
      'structuredQuery': {
        'from': [
          {'collectionId': collectionName},
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'updated_at'},
            'op': 'GREATER_THAN',
            'value': {'timestampValue': lastSyncedAt.toUtc().toIso8601String()},
          },
        },
        'orderBy': [
          {
            'field': {'fieldPath': 'updated_at'},
            'direction': 'ASCENDING',
          },
        ],
      },
    });
    final body = await _restPost(uri, requestBody);
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Di-wasto ang Firestore delta response.');
    }
    return decoded
        .whereType<Map>()
        .map((entry) {
          final document = entry['document'];
          if (document is! Map) return null;
          final name = document['name'];
          final fields = document['fields'];
          if (name is! String || fields is! Map) return null;
          final parsed = <String, Object?>{
            'firestore_id': name.split('/').last,
          };
          for (final field in fields.entries) {
            if (field.key is String) {
              parsed[field.key as String] = _firestoreRestValue(field.value);
            }
          }
          return parsed;
        })
        .whereType<Map<String, Object?>>()
        .toList();
  }

  Object? _firestoreRestValue(Object? value) {
    if (value is! Map) return null;
    if (value.containsKey('stringValue')) return value['stringValue'];
    if (value.containsKey('integerValue')) {
      return int.tryParse(value['integerValue'].toString());
    }
    if (value.containsKey('doubleValue')) {
      return double.tryParse(value['doubleValue'].toString());
    }
    if (value.containsKey('booleanValue')) return value['booleanValue'];
    if (value.containsKey('timestampValue')) return value['timestampValue'];
    if (value.containsKey('nullValue')) return null;
    if (value.containsKey('mapValue')) {
      final map = value['mapValue'];
      if (map is! Map) return null;
      final fields = map['fields'];
      if (fields is! Map) return <String, Object?>{};
      return <String, Object?>{
        for (final entry in fields.entries)
          if (entry.key is String)
            entry.key as String: _firestoreRestValue(entry.value),
      };
    }
    if (value.containsKey('arrayValue')) {
      final array = value['arrayValue'];
      if (array is! Map) return const <Object?>[];
      final values = array['values'];
      if (values is! List) return const <Object?>[];
      return values.map(_firestoreRestValue).toList();
    }
    return null;
  }

  Future<Map<int, String>> _downloadNewWordImages(
    List<Map<String, Object?>> rows,
  ) async {
    final downloaded = <int, String>{};
    final db = await database;
    final directory = await getApplicationDocumentsDirectory();
    final imageDirectory = Directory(join(directory.path, 'synced_images'));
    await imageDirectory.create(recursive: true);

    for (final row in rows) {
      if (row['is_deleted'] == true) continue;
      final imageUrl = row['image_url'] as String?;
      if (imageUrl == null || imageUrl.trim().isEmpty) continue;
      final id = _remoteId(row);
      final existing = await db.query(
        'words',
        columns: ['image_url', 'image_path'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      final existingPath = existing.isEmpty
          ? null
          : existing.first['image_path'] as String?;
      if ((existing.isEmpty ? null : existing.first['image_url']) == imageUrl &&
          existingPath != null &&
          existingPath.isNotEmpty &&
          await File(existingPath).exists()) {
        downloaded[id] = existingPath;
        continue;
      }

      final pathSegments = Uri.parse(imageUrl).pathSegments;
      final sourceName = pathSegments.isEmpty ? 'image' : pathSegments.last;
      final safeName = sourceName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File(join(imageDirectory.path, 'word_${id}_$safeName'));
      final imageUri = Uri.parse(imageUrl);
      if (Platform.operatingSystem == 'windows') {
        await _windowsCurlDownload(imageUri, file, fileLabel: 'larawan');
      } else {
        final response = await http
            .get(imageUri)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200) {
          throw HttpException(
            'Hindi ma-download ang larawan (${response.statusCode}).',
            uri: imageUri,
          );
        }
        await file.writeAsBytes(response.bodyBytes, flush: true);
      }
      downloaded[id] = file.path;
    }
    return downloaded;
  }

  Future<Map<int, String>> _downloadNewWordAudio(
    List<Map<String, Object?>> rows,
  ) async {
    final downloaded = <int, String>{};
    final db = await database;
    final directory = await getApplicationDocumentsDirectory();
    final audioDirectory = Directory(join(directory.path, 'audio'));
    await audioDirectory.create(recursive: true);

    for (final row in rows) {
      final id = _remoteId(row);
      final audioFile = File(join(audioDirectory.path, '$id.mp3'));
      final existing = await db.query(
        'words',
        columns: ['audio_url', 'local_audio_path'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      final existingAudioUrl = existing.isEmpty
          ? null
          : existing.first['audio_url'] as String?;
      final existingAudioPath = existing.isEmpty
          ? null
          : existing.first['local_audio_path'] as String?;
      final audioUrl = (row['audio_url'] as String?)?.trim() ?? '';

      if (row['is_deleted'] == true || audioUrl.isEmpty) {
        final pathsToDelete = {
          audioFile.path,
          if (existingAudioPath != null && existingAudioPath.isNotEmpty)
            existingAudioPath,
        };
        for (final path in pathsToDelete) {
          final file = File(path);
          if (await file.exists()) await file.delete();
        }
        downloaded[id] = '';
        continue;
      }

      if (existingAudioUrl == audioUrl) {
        final candidates = [
          if (existingAudioPath != null && existingAudioPath.isNotEmpty)
            existingAudioPath,
          audioFile.path,
        ];
        for (final path in candidates) {
          if (await File(path).exists()) {
            downloaded[id] = path;
            break;
          }
        }
        if (downloaded.containsKey(id)) continue;
      }

      final audioUri = Uri.parse(audioUrl);
      if (!const ['http', 'https'].contains(audioUri.scheme) ||
          audioUri.host.isEmpty) {
        throw FormatException('Di-wasto ang audio URL para sa salita $id.');
      }
      final temporaryFile = File('${audioFile.path}.download');
      try {
        if (Platform.operatingSystem == 'windows') {
          await _windowsCurlDownload(
            audioUri,
            temporaryFile,
            fileLabel: 'audio',
          );
        } else {
          final response = await http
              .get(audioUri)
              .timeout(const Duration(seconds: 30));
          if (response.statusCode != 200) {
            throw HttpException(
              'Hindi ma-download ang audio (${response.statusCode}).',
              uri: audioUri,
            );
          }
          if (response.bodyBytes.isEmpty) {
            throw HttpException('Walang laman ang audio file.', uri: audioUri);
          }
          await temporaryFile.writeAsBytes(response.bodyBytes, flush: true);
        }
        if (!await temporaryFile.exists() ||
            await temporaryFile.length() == 0) {
          throw HttpException('Walang laman ang audio file.', uri: audioUri);
        }
        if (await audioFile.exists()) await audioFile.delete();
        await temporaryFile.rename(audioFile.path);
      } finally {
        if (await temporaryFile.exists()) await temporaryFile.delete();
      }

      if (existingAudioPath != null &&
          existingAudioPath.isNotEmpty &&
          existingAudioPath != audioFile.path) {
        final previousFile = File(existingAudioPath);
        if (await previousFile.exists()) await previousFile.delete();
      }
      downloaded[id] = audioFile.path;
    }
    return downloaded;
  }

  Future<Map<int, String>> _downloadChapterImages(
    List<Map<String, Object?>> rows,
  ) async {
    final downloaded = <int, String>{};
    final db = await database;
    final directory = await getApplicationDocumentsDirectory();
    final imageDirectory = Directory(join(directory.path, 'synced_images'));
    await imageDirectory.create(recursive: true);

    for (final row in rows) {
      if (row['is_deleted'] == true) continue;
      final imageUrl = row['image_url'] as String?;
      if (imageUrl == null || imageUrl.trim().isEmpty) continue;
      final number = _remoteId(row);
      final existing = await db.query(
        'chapters',
        columns: ['image_url', 'image_path'],
        where: 'number = ?',
        whereArgs: [number],
        limit: 1,
      );
      final existingPath = existing.isEmpty
          ? null
          : existing.first['image_path'] as String?;
      if ((existing.isEmpty ? null : existing.first['image_url']) == imageUrl &&
          existingPath != null &&
          existingPath.isNotEmpty &&
          await File(existingPath).exists()) {
        downloaded[number] = existingPath;
        continue;
      }

      final imageUri = Uri.parse(imageUrl);
      final pathSegments = imageUri.pathSegments;
      final sourceName = pathSegments.isEmpty ? 'chapter' : pathSegments.last;
      final safeName = sourceName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File(
        join(imageDirectory.path, 'chapter_${number}_$safeName'),
      );
      if (Platform.operatingSystem == 'windows') {
        await _windowsCurlDownload(imageUri, file, fileLabel: 'larawan');
      } else {
        final response = await http
            .get(imageUri)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200) {
          throw HttpException(
            'Hindi ma-download ang larawan (${response.statusCode}).',
            uri: imageUri,
          );
        }
        await file.writeAsBytes(response.bodyBytes, flush: true);
      }
      downloaded[number] = file.path;
    }
    return downloaded;
  }

  Future<int> _applyRemoteWord(
    Transaction transaction,
    Map<String, Object?> row,
    Map<int, String> downloadedImages,
    Map<int, String> downloadedAudio,
  ) async {
    final id = _remoteId(row);
    final updatedAt = _remoteTimestamp(row['updated_at']);
    final deleted = row['is_deleted'] == true;
    if (deleted) {
      return await transaction.update(
        'words',
        {
          'is_deleted': 1,
          'local_audio_path': null,
          'updated_at': updatedAt.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    final existing = await transaction.query(
      'words',
      columns: ['is_saved'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final imageUrl = (row['image_url'] as String?)?.trim() ?? '';
    final imagePath =
        downloadedImages[id] ?? (row['image_path'] as String?)?.trim() ?? '';
    final audioUrl = (row['audio_url'] as String?)?.trim() ?? '';
    final localAudioPath = downloadedAudio[id] ?? '';
    await transaction.insert('words', {
      'id': id,
      'term': row['term'] as String,
      'definition': row['definition'] as String,
      'kabanata': row['kabanata'] as int?,
      'part_of_speech': row['part_of_speech'] as String?,
      'synonyms': row['synonyms'] as String?,
      'antonyms': row['antonyms'] as String?,
      'sample_sentence': row['sample_sentence'] as String?,
      'image_path': imagePath,
      'image_url': imageUrl,
      'audio_url': audioUrl.isEmpty ? null : audioUrl,
      'local_audio_path': localAudioPath.isEmpty ? null : localAudioPath,
      'is_saved':
          (existing.isEmpty ? null : existing.first['is_saved'] as int?) ??
          ((row['is_saved'] as num?)?.toInt() ?? 0),
      'updated_at': updatedAt.toIso8601String(),
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return 1;
  }

  Future<int> _applyRemoteChapter(
    Transaction transaction,
    Map<String, Object?> row,
    Map<int, String> downloadedImages,
  ) async {
    final number = _remoteId(row);
    final updatedAt = _remoteTimestamp(row['updated_at']);
    final deleted = row['is_deleted'] == true;
    if (deleted) {
      return await transaction.update(
        'chapters',
        {'is_deleted': 1, 'updated_at': updatedAt.toIso8601String()},
        where: 'number = ? AND is_deleted = 0',
        whereArgs: [number],
      );
    }
    final imageUrl = (row['image_url'] as String?)?.trim() ?? '';
    final title = row['title'] as String;
    final description = row['description'] as String;
    final existing = await transaction.query(
      'chapters',
      columns: [
        'title',
        'description',
        'image_url',
        'updated_at',
        'is_deleted',
      ],
      where: 'number = ?',
      whereArgs: [number],
      limit: 1,
    );
    final existingChapter = existing.isEmpty ? null : existing.first;
    final hasContentChanged =
        existingChapter == null ||
        existingChapter['title'] != title ||
        existingChapter['description'] != description ||
        ((existingChapter['image_url'] as String?)?.trim() ?? '') != imageUrl ||
        existingChapter['updated_at'] != updatedAt.toIso8601String() ||
        (existingChapter['is_deleted'] as int? ?? 0) != 0;
    await transaction.insert('chapters', {
      'number': number,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'image_path': downloadedImages[number] ?? '',
      'updated_at': updatedAt.toIso8601String(),
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return hasContentChanged ? 1 : 0;
  }

  Future<int> _applyRemoteQuiz(
    Transaction transaction,
    Map<String, Object?> row,
  ) async {
    final id = _remoteId(row);
    final updatedAt = _remoteTimestamp(row['updated_at']);
    final deleted = row['is_deleted'] == true;
    if (deleted) {
      return await transaction.update(
        'quiz_drafts',
        {'is_deleted': 1, 'updated_at': updatedAt.toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    final createdAt = row['created_at'] is Timestamp
        ? (row['created_at'] as Timestamp).toDate().toUtc()
        : row['created_at'] is String
        ? _remoteTimestamp(row['created_at'])
        : updatedAt;
    await transaction.insert('quiz_drafts', {
      'id': id,
      'name': row['name'] as String,
      'mode': row['mode'] as String,
      'source': row['source'] as String,
      'kabanata_number': row['kabanata_number'] as int?,
      'questions': row['questions'] as String,
      'quiz_origin': 'admin',
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return 1;
  }

  Future<int> _applyRemoteAnnouncement(
    Transaction transaction,
    Map<String, Object?> row,
  ) async {
    final id = _remoteId(row);
    final updatedAt = _remoteTimestamp(row['updated_at']);
    final deleted = row['is_deleted'] == true;
    if (deleted) {
      return await transaction.update(
        'announcements',
        {'is_deleted': 1, 'updated_at': updatedAt.toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    final createdAt = row['created_at'] is Timestamp
        ? (row['created_at'] as Timestamp).toDate().toUtc()
        : row['created_at'] is String
        ? _remoteTimestamp(row['created_at'])
        : updatedAt;
    await transaction.insert('announcements', {
      'id': id,
      'title': row['title'] as String,
      'body': row['body'] as String,
      'type': row['type'] as String,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return 1;
  }

  int _remoteId(Map<String, Object?> row) {
    final id = row['id'];
    if (id is int) return id;
    if (id is num) return id.toInt();
    final firestoreId = row['firestore_id'] as String?;
    final parsed = int.tryParse(firestoreId ?? '');
    if (parsed == null) {
      throw FormatException('Di-wasto ang remote id: $firestoreId');
    }
    return parsed;
  }

  DateTime _remoteTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed.toUtc();
    }
    throw FormatException('Di-wasto ang remote updated_at.');
  }

  Future<Map<String, Object?>> getGrowthStats() async {
    final activities = await getActivities();
    final now = DateTime.now();
    final completedDays = <DateTime>{};
    var earnedScore = 0;
    var possibleScore = 0;
    final weekCounts = List<int>.filled(7, 0);

    for (final activity in activities) {
      final date = DateTime.tryParse(activity['date'] as String? ?? '');
      if (date == null) continue;
      final day = DateTime.utc(date.year, date.month, date.day);
      completedDays.add(day);
      earnedScore += (activity['score'] as int?) ?? 0;
      possibleScore += (activity['max_score'] as int?) ?? 100;
      final today = DateTime.utc(now.year, now.month, now.day);
      final daysAgo = today.difference(day).inDays;
      if (daysAgo >= 0 && daysAgo < 7) {
        weekCounts[6 - daysAgo]++;
      }
    }

    var currentStreak = 0;
    var streakDay = DateTime.utc(now.year, now.month, now.day);
    if (!completedDays.contains(streakDay)) {
      streakDay = streakDay.subtract(const Duration(days: 1));
    }
    while (completedDays.contains(streakDay)) {
      currentStreak++;
      streakDay = streakDay.subtract(const Duration(days: 1));
    }

    final averageScore = possibleScore == 0
        ? 0.0
        : (earnedScore / possibleScore).clamp(0.0, 1.0).toDouble();
    return {
      'activityCount': activities.length,
      'currentStreak': currentStreak,
      'averageScore': averageScore,
      'earnedScore': earnedScore,
      'weeklyActivityCounts': weekCounts,
    };
  }

  Future<List<Map<String, Object?>>> getRewards({
    required int streakDays,
    required int readingMinutes,
  }) async {
    final db = await database;
    final values = await _refreshRewards(
      db,
      streakDays: streakDays,
      readingMinutes: readingMinutes,
    );
    final rewards = await db.rawQuery('''
      SELECT reward_definitions.*, user_rewards.unlocked_at
      FROM reward_definitions
      LEFT JOIN user_rewards ON reward_definitions.id = user_rewards.reward_id
      ORDER BY reward_definitions.threshold
    ''');
    return rewards
        .map(
          (reward) => <String, Object?>{
            ...reward,
            'current_value': values[reward['metric']] ?? 0,
          },
        )
        .toList();
  }

  List<String> takeNewlyUnlockedRewards() {
    final unlocked = List<String>.of(_pendingRewardUnlocks);
    _pendingRewardUnlocks.clear();
    return unlocked;
  }

  Future<Map<String, int>> _refreshRewards(
    Database db, {
    int? streakDays,
    int? readingMinutes,
  }) async {
    final stats = await getGrowthStats();
    final savedWordCount = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) AS count FROM words WHERE is_saved = 1',
      ),
    );
    final discoveredWordCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) AS count FROM word_discoveries'),
    );
    final quizRows = await db.query(
      'activities',
      columns: ['score', 'max_score', 'is_first_try'],
      where: 'is_quiz = 1',
    );
    final perfectFirstTryCount = quizRows
        .where(
          (quiz) =>
              quiz['is_first_try'] == 1 &&
              (quiz['max_score'] as int) > 0 &&
              quiz['score'] == quiz['max_score'],
        )
        .length;
    final values = <String, int>{
      'streak': streakDays ?? 0,
      'activity_count': stats['activityCount'] as int,
      'total_score': stats['earnedScore'] as int,
      'saved_words': savedWordCount ?? 0,
      'discovered_words': discoveredWordCount ?? 0,
      'quiz_count': quizRows.length,
      'perfect_first_try': perfectFirstTryCount,
      'reading_minutes': readingMinutes ?? 0,
    };
    final definitions = await db.query('reward_definitions');
    final existingUnlocks = (await db.query('user_rewards'))
        .map((reward) => reward['reward_id'] as String)
        .toSet();
    final batch = db.batch();
    final newlyUnlocked = <String>[];
    for (final reward in definitions) {
      final metric = reward['metric'] as String;
      final threshold = reward['threshold'] as int;
      if ((values[metric] ?? 0) >= threshold) {
        if (!existingUnlocks.contains(reward['id'])) {
          newlyUnlocked.add(reward['title'] as String);
        }
        batch.insert('user_rewards', {
          'reward_id': reward['id'],
          'unlocked_at': DateTime.now().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    await batch.commit(noResult: true);
    _pendingRewardUnlocks.addAll(newlyUnlocked);
    return values;
  }

  Future<bool> getSpeakWordOfDaySetting() async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: ['speak_word_of_day'],
      limit: 1,
    );
    return rows.isNotEmpty && rows.first['setting_value'] == '1';
  }

  Future<void> setSpeakWordOfDaySetting(bool enabled) async {
    final db = await database;
    await db.insert('app_settings', {
      'setting_key': 'speak_word_of_day',
      'setting_value': enabled ? '1' : '0',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
