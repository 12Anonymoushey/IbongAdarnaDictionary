import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database_helper.dart';
import 'pilak_product.dart';
import '../../services/app_feedback.dart';

int calculateQuizPilak(int score, int attempts) {
  if (score < 0 || attempts < 0) {
    throw ArgumentError(
      'Hindi maaaring negatibo ang iskor at bilang ng pagsubok.',
    );
  }
  final multiplier = math.max(0.0, 1 - (0.33 * attempts));
  if (score == 0 || multiplier == 0) return 0;
  return math.max(1, (score * multiplier).floor());
}

int calculateAdarnaQuizPilak(
  int score,
  int attempts, {
  required bool adarnaModeEnabled,
}) {
  return calculateQuizPilak(score, attempts) * (adarnaModeEnabled ? 2 : 1);
}

int calculateReadingPilak(int minutes) {
  if (minutes < 0) {
    throw ArgumentError.value(minutes, 'minutes', 'Hindi maaaring negatibo.');
  }
  return (15 * (math.log(minutes + 1) / math.ln2)).floor();
}

int calculateDailyStreakPilak(int days) {
  if (days < 0) {
    throw ArgumentError.value(days, 'days', 'Hindi maaaring negatibo.');
  }
  return 10 + (5 * math.min(days, 14));
}

bool shouldEarnAdarnaHeart({
  required int score,
  required int maxScore,
  required bool firstTry,
}) {
  if (score < 0 || maxScore < 0 || score > maxScore) {
    throw ArgumentError(
      'Dapat nasa pagitan ng sero at pinakamataas na iskor ang iskor sa pagsusulit.',
    );
  }
  return firstTry && maxScore > 0 && score * 4 >= maxScore * 3;
}

class QuizCompletionReward {
  const QuizCompletionReward({required this.pilak, required this.earnedHeart});

  final int pilak;
  final bool earnedHeart;
}

class PilakService extends ChangeNotifier {
  PilakService._();

  static final PilakService instance = PilakService._();
  static const _storageKey = 'pilak_economy_state';
  static const _hours24 = Duration(hours: 24);
  static const adarnaHeartRecoveryInterval = Duration(minutes: 30);

  SharedPreferences? _preferences;
  Future<void>? _initialization;
  Future<void> _transactionTail = Future<void>.value();
  int _balance = 0;
  final Set<String> _purchasedItemIds = {};
  final ValueNotifier<String?> _activeThemeIdListenable = ValueNotifier(null);
  String? _activeThemeId;
  int _streakDays = 0;
  DateTime? _lastLoginAt;
  DateTime? _streakFreezeUntil;
  int _quizDecayResetCredits = 0;
  String? _readingDate;
  int _readingMinutesToday = 0;
  bool _adarnaModeEnabled = false;
  int _adarnaHearts = 3;
  DateTime? _adarnaHeartRecoveryAt;
  bool _adarnaHapticsEnabled = false;
  final List<Map<String, Object?>> _transactions = [];
  final Map<String, int> _readingHistory = {};
  final List<String> _loginHistory = [];
  int _longestStreak = 0;
  bool _isInitialized = false;

  int get balance => _balance;
  Set<String> get purchasedItemIds => Set.unmodifiable(_purchasedItemIds);
  int get totalReadingMinutes =>
      _readingHistory.values.fold<int>(0, (total, minutes) => total + minutes);
  String? get activeThemeId => _activeThemeId;
  ValueListenable<String?> get activeThemeIdListenable =>
      _activeThemeIdListenable;
  int get streakDays => _streakDays;
  bool hasLoggedInOn(DateTime date) => _loginHistory.contains(_dateKey(date));
  bool get isInitialized => _isInitialized;
  bool get hasActiveStreakFreeze =>
      _streakFreezeUntil?.isAfter(DateTime.now()) ?? false;
  int get quizDecayResetCredits => _quizDecayResetCredits;
  bool get adarnaModeEnabled => _adarnaModeEnabled;
  int get adarnaHearts => _adarnaHearts;
  bool get adarnaHapticsEnabled => _adarnaHapticsEnabled;
  Duration? get adarnaHeartRecoveryRemaining {
    final recoveryAt = _adarnaHeartRecoveryAt;
    if (_adarnaHearts >= 3 || recoveryAt == null) return null;
    final remaining = recoveryAt.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void _publishActiveThemeId() {
    if (_activeThemeIdListenable.value != _activeThemeId) {
      _activeThemeIdListenable.value = _activeThemeId;
    }
  }

  Future<void> initialize() => _initialization ??= _loadState();

  Future<void> _loadState() async {
    _preferences = await SharedPreferences.getInstance();
    final rawState = _preferences!.getString(_storageKey);
    var normalizedEmptyHeartMode = false;
    if (rawState != null) {
      final decoded = jsonDecode(rawState);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Dapat JSON object ang nakaimbak na tala ng Pilak.',
        );
      }
      final balance = decoded['balance'];
      final purchased = decoded['purchasedItemIds'];
      if (balance is! int || balance < 0 || purchased is! List) {
        throw const FormatException('Di-wasto ang nakaimbak na tala ng Pilak.');
      }
      _balance = balance;
      _purchasedItemIds
        ..clear()
        ..addAll(purchased.whereType<String>());
      _activeThemeId = decoded['activeThemeId'] as String?;
      _streakDays = decoded['streakDays'] as int? ?? 0;
      _lastLoginAt = DateTime.tryParse(decoded['lastLoginAt'] as String? ?? '');
      _streakFreezeUntil = DateTime.tryParse(
        decoded['streakFreezeUntil'] as String? ?? '',
      );
      _quizDecayResetCredits = decoded['quizDecayResetCredits'] as int? ?? 0;
      _readingDate = decoded['readingDate'] as String?;
      _readingMinutesToday = decoded['readingMinutesToday'] as int? ?? 0;
      _adarnaModeEnabled = decoded['adarnaModeEnabled'] as bool? ?? false;
      _adarnaHearts = (decoded['adarnaHearts'] as int? ?? 3).clamp(0, 3);
      if (_adarnaModeEnabled && _adarnaHearts == 0) {
        _adarnaModeEnabled = false;
        normalizedEmptyHeartMode = true;
      }
      _adarnaHeartRecoveryAt = DateTime.tryParse(
        decoded['adarnaHeartRecoveryAt'] as String? ?? '',
      );
      _adarnaHapticsEnabled = decoded['adarnaHapticsEnabled'] as bool? ?? false;
      _transactions
        ..clear()
        ..addAll(_mapList(decoded['pilakTransactions']));
      final readingHistory = decoded['readingHistory'];
      if (readingHistory is Map) {
        _readingHistory
          ..clear()
          ..addEntries(
            readingHistory.entries
                .where((entry) => entry.value is int)
                .map(
                  (entry) => MapEntry(entry.key.toString(), entry.value as int),
                ),
          );
      }
      _loginHistory
        ..clear()
        ..addAll((decoded['loginHistory'] as List? ?? []).whereType<String>());
      _longestStreak = decoded['longestStreak'] as int? ?? _streakDays;
    }
    if (normalizedEmptyHeartMode) await _saveState();
    _isInitialized = true;
    _publishActiveThemeId();
    notifyListeners();
  }

  Future<void> _saveState() async {
    final preferences = _preferences;
    if (preferences == null) {
      throw StateError('Dapat ihanda muna ang serbisyo ng Pilak bago magtala.');
    }
    final state = {
      'balance': _balance,
      'purchasedItemIds': _purchasedItemIds.toList()..sort(),
      'activeThemeId': _activeThemeId,
      'streakDays': _streakDays,
      'lastLoginAt': _lastLoginAt?.toIso8601String(),
      'streakFreezeUntil': _streakFreezeUntil?.toIso8601String(),
      'quizDecayResetCredits': _quizDecayResetCredits,
      'readingDate': _readingDate,
      'readingMinutesToday': _readingMinutesToday,
      'adarnaModeEnabled': _adarnaModeEnabled,
      'adarnaHearts': _adarnaHearts,
      'adarnaHeartRecoveryAt': _adarnaHeartRecoveryAt?.toIso8601String(),
      'adarnaHapticsEnabled': _adarnaHapticsEnabled,
      'pilakTransactions': _transactions,
      'readingHistory': _readingHistory,
      'loginHistory': _loginHistory,
      'longestStreak': _longestStreak,
    };
    if (!await preferences.setString(_storageKey, jsonEncode(state))) {
      throw StateError('Hindi maitala ang balanse ng Pilak.');
    }
  }

  List<Map<String, Object?>> _mapList(Object? value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, Object?>.from(item))
        .toList();
  }

  void _addTransaction(
    int delta,
    String category, {
    DateTime? at,
    String? label,
    int? attempt,
  }) {
    _transactions.add({
      'date': (at ?? DateTime.now()).toIso8601String(),
      'delta': delta,
      'balance': _balance,
      'category': category,
      if (label case final String labelValue) 'label': labelValue,
      if (attempt case final int attemptValue) 'attempt': attemptValue,
    });
    if (_transactions.length > 2000) {
      _transactions.removeRange(0, _transactions.length - 2000);
    }
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _transactionTail = _transactionTail.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<bool> purchase(String productId) async {
    await initialize();
    return _serialized(() async {
      final product = pilakProductById(productId);
      if (product == null) throw ArgumentError.value(productId, 'productId');
      final repeatable =
          productId == 'streak_freeze' || productId == 'quiz_decay_reset';
      if (!repeatable && _purchasedItemIds.contains(productId)) return false;
      if (_balance < product.price) return false;

      final previousBalance = _balance;
      final wasPurchased = _purchasedItemIds.contains(productId);
      final previousCredits = _quizDecayResetCredits;
      final previousFreeze = _streakFreezeUntil;
      final previousTransactions = List<Map<String, Object?>>.of(_transactions);
      _balance -= product.price;
      if (product.price > 0) _addTransaction(-product.price, 'marketplace');
      _purchasedItemIds.add(productId);
      if (productId == 'streak_freeze') {
        _streakFreezeUntil = DateTime.now().add(_hours24);
      } else if (productId == 'quiz_decay_reset') {
        _quizDecayResetCredits++;
      }
      try {
        await _saveState();
      } catch (_) {
        _balance = previousBalance;
        if (!wasPurchased) _purchasedItemIds.remove(productId);
        _quizDecayResetCredits = previousCredits;
        _streakFreezeUntil = previousFreeze;
        _transactions
          ..clear()
          ..addAll(previousTransactions);
        rethrow;
      }
      _publishActiveThemeId();
      notifyListeners();
      AppFeedback.show(
        product.price == 0
            ? 'Ginamit nang libre ang ${product.name}.'
            : 'Binili ang ${product.name} kapalit ng ${product.price} Pilak.',
      );
      return true;
    });
  }

  bool owns(String productId) {
    final product = pilakProductById(productId);
    return product != null && product.category != PilakProductCategory.theme ||
        _purchasedItemIds.contains(productId);
  }

  Future<void> setAdarnaModeEnabled(bool enabled) async {
    await initialize();
    await _serialized(() async {
      if (enabled && _adarnaHearts == 0) {
        throw StateError(
          'Maghintay munang makabawi ng isang puso bago buksan ang Paraan ng Adarna.',
        );
      }
      if (_adarnaModeEnabled == enabled) return;
      final previous = _adarnaModeEnabled;
      final previousRecoveryAt = _adarnaHeartRecoveryAt;
      _adarnaModeEnabled = enabled;
      _applyAdarnaHeartRecovery(DateTime.now());
      if (enabled && _adarnaHearts < 3 && _adarnaHeartRecoveryAt == null) {
        _adarnaHeartRecoveryAt = DateTime.now().add(
          adarnaHeartRecoveryInterval,
        );
      }
      try {
        await _saveState();
      } catch (_) {
        _adarnaModeEnabled = previous;
        _adarnaHeartRecoveryAt = previousRecoveryAt;
        rethrow;
      }
      notifyListeners();
      AppFeedback.show(
        enabled
            ? 'Nakaandar ang Paraan ng Adarna.'
            : 'Hindi nakaandar ang Paraan ng Adarna.',
      );
    });
  }

  Future<void> setAdarnaHapticsEnabled(bool enabled) async {
    await initialize();
    await _serialized(() async {
      if (_adarnaHapticsEnabled == enabled) return;
      final previous = _adarnaHapticsEnabled;
      _adarnaHapticsEnabled = enabled;
      try {
        await _saveState();
      } catch (_) {
        _adarnaHapticsEnabled = previous;
        rethrow;
      }
      notifyListeners();
    });
  }

  bool _applyAdarnaHeartRecovery(DateTime now) {
    if (_adarnaHearts >= 3) {
      if (_adarnaHeartRecoveryAt == null) return false;
      _adarnaHeartRecoveryAt = null;
      return true;
    }

    var recoveryAt = _adarnaHeartRecoveryAt;
    if (recoveryAt == null) {
      _adarnaHeartRecoveryAt = now.add(adarnaHeartRecoveryInterval);
      return true;
    }
    if (recoveryAt.isAfter(now)) return false;

    final elapsedIntervals =
        now.difference(recoveryAt).inMicroseconds ~/
            adarnaHeartRecoveryInterval.inMicroseconds +
        1;
    final recovered = math.min(3 - _adarnaHearts, elapsedIntervals);
    _adarnaHearts += recovered;
    _adarnaHeartRecoveryAt = _adarnaHearts == 3
        ? null
        : recoveryAt.add(adarnaHeartRecoveryInterval * elapsedIntervals);
    return true;
  }

  Future<void> _playHaptic(Future<void> Function() feedback) async {
    try {
      await feedback();
    } on MissingPluginException {
      // Haptics are optional on platforms that do not provide the plugin.
    } on PlatformException {
      // Haptics are optional when the platform does not support them.
    }
  }

  Future<void> refreshAdarnaHeartRecovery({DateTime? at}) async {
    await initialize();
    await _serialized(() async {
      final previousHearts = _adarnaHearts;
      final previousRecoveryAt = _adarnaHeartRecoveryAt;
      if (!_applyAdarnaHeartRecovery(at ?? DateTime.now())) return;
      try {
        await _saveState();
      } catch (_) {
        _adarnaHearts = previousHearts;
        _adarnaHeartRecoveryAt = previousRecoveryAt;
        rethrow;
      }
      notifyListeners();
      if (_adarnaHearts > previousHearts) {
        if (_adarnaHapticsEnabled) {
          await _playHaptic(HapticFeedback.lightImpact);
        }
        AppFeedback.show(
          _adarnaHearts - previousHearts == 1
              ? 'Nabawi ang isang puso. Natitira: $_adarnaHearts sa 3.'
              : 'Nabawi ang ${_adarnaHearts - previousHearts} puso. Natitira: $_adarnaHearts sa 3.',
        );
      }
    });
  }

  Future<void> spendAdarnaHeartForWord({DateTime? at}) async {
    await initialize();
    await _serialized(() async {
      if (!_adarnaModeEnabled) return;
      final now = at ?? DateTime.now();
      final previousHearts = _adarnaHearts;
      final previousRecoveryAt = _adarnaHeartRecoveryAt;
      final previousMode = _adarnaModeEnabled;
      _applyAdarnaHeartRecovery(now);
      if (_adarnaHearts == 0) {
        _adarnaModeEnabled = false;
        if (previousRecoveryAt != _adarnaHeartRecoveryAt ||
            previousMode != _adarnaModeEnabled) {
          try {
            await _saveState();
          } catch (_) {
            _adarnaHearts = previousHearts;
            _adarnaHeartRecoveryAt = previousRecoveryAt;
            _adarnaModeEnabled = previousMode;
            rethrow;
          }
          notifyListeners();
          AppFeedback.show(
            'Naubos ang mga puso. Naka-off ang Paraan ng Adarna; maaari ka pa ring magbasa habang bumabawi ng puso.',
          );
        }
        return;
      }
      _adarnaHearts--;
      if (_adarnaHearts == 0) _adarnaModeEnabled = false;
      _adarnaHeartRecoveryAt ??= now.add(adarnaHeartRecoveryInterval);
      try {
        await _saveState();
      } catch (_) {
        _adarnaHearts = previousHearts;
        _adarnaHeartRecoveryAt = previousRecoveryAt;
        _adarnaModeEnabled = previousMode;
        rethrow;
      }
      notifyListeners();
      if (_adarnaHapticsEnabled) {
        await _playHaptic(HapticFeedback.selectionClick);
      }
    });
  }

  Future<void> restoreAdarnaHeartsForTesting() async {
    await initialize();
    await _serialized(() async {
      final previousHearts = _adarnaHearts;
      final previousRecoveryAt = _adarnaHeartRecoveryAt;
      _adarnaHearts = 3;
      _adarnaHeartRecoveryAt = null;
      try {
        await _saveState();
      } catch (_) {
        _adarnaHearts = previousHearts;
        _adarnaHeartRecoveryAt = previousRecoveryAt;
        rethrow;
      }
      notifyListeners();
      AppFeedback.show('Naibalik na sa tatlo ang mga puso ng Adarna.');
    });
  }

  Future<void> setBalanceForTesting(int balance) async {
    if (balance < 0) {
      throw ArgumentError.value(balance, 'balance', 'Hindi maaaring negatibo.');
    }
    await initialize();
    await _serialized(() async {
      final previousBalance = _balance;
      final previousTransactions = List<Map<String, Object?>>.of(_transactions);
      _balance = balance;
      _addTransaction(balance - previousBalance, 'developer_adjustment');
      try {
        await _saveState();
      } catch (_) {
        _balance = previousBalance;
        _transactions
          ..clear()
          ..addAll(previousTransactions);
        rethrow;
      }
      notifyListeners();
      AppFeedback.show('Itinakda ang balanse ng Pilak sa $balance.');
    });
  }

  Future<bool> activateTheme(String productId) async {
    await initialize();
    return _serialized(() async {
      final product = pilakProductById(productId);
      if (product?.themeId == null || !owns(productId)) return false;
      final previousTheme = _activeThemeId;
      _activeThemeId = product!.themeId;
      try {
        await _saveState();
      } catch (_) {
        _activeThemeId = previousTheme;
        rethrow;
      }
      _publishActiveThemeId();
      notifyListeners();
      return true;
    });
  }

  Future<bool> activateDefaultTheme() async {
    await initialize();
    return _serialized(() async {
      if (_activeThemeId == null) return true;
      final previousTheme = _activeThemeId;
      _activeThemeId = null;
      try {
        await _saveState();
      } catch (_) {
        _activeThemeId = previousTheme;
        rethrow;
      }
      _publishActiveThemeId();
      notifyListeners();
      return true;
    });
  }

  Future<QuizCompletionReward> completeQuiz({
    required String activityType,
    required int score,
    required int maxScore,
    required String details,
    bool pilakEligible = true,
  }) async {
    await initialize();
    if (score < 0 || maxScore < 0 || score > maxScore) {
      throw ArgumentError(
        'Dapat nasa pagitan ng sero at pinakamataas na iskor ang iskor sa pagsusulit.',
      );
    }
    return _serialized(() async {
      final now = DateTime.now();
      final allAttemptsBefore = await DatabaseHelper.instance
          .countActivityAttempts(activityType);
      final pilakLocked =
          !pilakEligible ||
          await DatabaseHelper.instance.isQuizPilakLocked(activityType);
      final isFirstTry = allAttemptsBefore == 0;
      final isAdarnaFirstTry = _adarnaModeEnabled && isFirstTry;
      final heartsBeforeRecovery = _adarnaHearts;
      final recoveryAtBeforeRecovery = _adarnaHeartRecoveryAt;
      _applyAdarnaHeartRecovery(now);
      final resetUsed = !pilakLocked && _quizDecayResetCredits > 0;
      final pilak = pilakLocked
          ? 0
          : calculateAdarnaQuizPilak(
              score,
              resetUsed ? 0 : allAttemptsBefore,
              adarnaModeEnabled: _adarnaModeEnabled,
            );
      final previousBalance = _balance;
      final previousCredits = _quizDecayResetCredits;
      final previousHearts = _adarnaHearts;
      final previousTransactions = List<Map<String, Object?>>.of(_transactions);
      if (_adarnaModeEnabled &&
          shouldEarnAdarnaHeart(
            score: score,
            maxScore: maxScore,
            firstTry: isAdarnaFirstTry,
          )) {
        _adarnaHearts = math.min(3, _adarnaHearts + 1);
      }
      if (_adarnaHearts >= 3) {
        _adarnaHeartRecoveryAt = null;
      } else {
        _adarnaHeartRecoveryAt ??= now.add(adarnaHeartRecoveryInterval);
      }
      try {
        await DatabaseHelper.instance.insertActivity(
          type: activityType,
          score: score,
          maxScore: maxScore,
          details: details,
          isQuiz: true,
          isFirstTry: isFirstTry,
        );
        _balance += pilak;
        if (!pilakLocked) {
          _addTransaction(
            pilak,
            'quiz',
            label: activityType,
            attempt: allAttemptsBefore + 1,
          );
        }
        if (resetUsed) _quizDecayResetCredits--;
        await _saveState();
      } catch (_) {
        _balance = previousBalance;
        _quizDecayResetCredits = previousCredits;
        _adarnaHearts = heartsBeforeRecovery;
        _adarnaHeartRecoveryAt = recoveryAtBeforeRecovery;
        _transactions
          ..clear()
          ..addAll(previousTransactions);
        rethrow;
      }
      notifyListeners();
      final earnedHeart = _adarnaHearts > previousHearts;
      if ((pilak > 0 || earnedHeart) && _adarnaHapticsEnabled) {
        await _playHaptic(HapticFeedback.lightImpact);
      }
      AppFeedback.showBadges(
        DatabaseHelper.instance.takeNewlyUnlockedRewards(),
      );
      return QuizCompletionReward(pilak: pilak, earnedHeart: earnedHeart);
    });
  }

  Future<int> rewardActiveReading(int minutes) async {
    await initialize();
    if (minutes < 0) {
      throw ArgumentError.value(minutes, 'minutes', 'Hindi maaaring negatibo.');
    }
    return _serialized(() async {
      final today = _dateKey(DateTime.now());
      final previousDate = _readingDate;
      final previousMinutes = _readingMinutesToday;
      final previousBalance = _balance;
      final previousHistoryValue = _readingHistory[today];
      final previousTransactions = List<Map<String, Object?>>.of(_transactions);
      if (_readingDate != today) {
        _readingDate = today;
        _readingMinutesToday = 0;
      }
      final oldReward = calculateReadingPilak(_readingMinutesToday);
      _readingMinutesToday += minutes;
      _readingHistory[today] = _readingMinutesToday;
      final reward = calculateReadingPilak(_readingMinutesToday) - oldReward;
      _balance += reward;
      if (reward > 0) _addTransaction(reward, 'reading');
      try {
        await _saveState();
      } catch (_) {
        _readingDate = previousDate;
        _readingMinutesToday = previousMinutes;
        _balance = previousBalance;
        if (previousHistoryValue == null) {
          _readingHistory.remove(today);
        } else {
          _readingHistory[today] = previousHistoryValue;
        }
        _transactions
          ..clear()
          ..addAll(previousTransactions);
        rethrow;
      }
      notifyListeners();
      if (reward > 0) {
        AppFeedback.showPilakReward(
          'Nakuha mo ang $reward Pilak mula sa pagbabasa.',
        );
      }
      return reward;
    });
  }

  Future<int> recordDailyLogin({DateTime? at}) async {
    await initialize();
    return _serialized(() async {
      final now = at ?? DateTime.now();
      final previousLogin = _lastLoginAt;
      final previousStreak = _streakDays;
      final previousFreeze = _streakFreezeUntil;
      final previousLongestStreak = _longestStreak;
      final previousLoginHistory = List<String>.of(_loginHistory);
      if (previousLogin != null && _dateKey(previousLogin) == _dateKey(now)) {
        return 0;
      }
      if (previousLogin == null) {
        _streakDays = 1;
      } else {
        final elapsedDays = DateTime(now.year, now.month, now.day)
            .difference(
              DateTime(
                previousLogin.year,
                previousLogin.month,
                previousLogin.day,
              ),
            )
            .inDays;
        if (elapsedDays == 1) {
          _streakDays++;
        } else if (elapsedDays > 1 && hasActiveStreakFreeze) {
          _streakFreezeUntil = null;
        } else {
          _streakDays = 1;
        }
      }
      _lastLoginAt = now;
      _longestStreak = math.max(_longestStreak, _streakDays);
      final loginDate = _dateKey(now);
      if (!_loginHistory.contains(loginDate)) {
        _loginHistory.add(loginDate);
        _loginHistory.sort();
      }
      final reward = calculateDailyStreakPilak(_streakDays);
      try {
        await _credit(reward, category: 'streak', at: now);
        return reward;
      } catch (_) {
        _streakDays = previousStreak;
        _lastLoginAt = previousLogin;
        _streakFreezeUntil = previousFreeze;
        _longestStreak = previousLongestStreak;
        _loginHistory
          ..clear()
          ..addAll(previousLoginHistory);
        rethrow;
      }
    });
  }

  Future<void> _credit(
    int amount, {
    required String category,
    DateTime? at,
  }) async {
    if (amount < 0) throw ArgumentError.value(amount, 'amount');
    final previousBalance = _balance;
    final previousTransactions = List<Map<String, Object?>>.of(_transactions);
    _balance += amount;
    _addTransaction(amount, category, at: at);
    try {
      await _saveState();
    } catch (_) {
      _balance = previousBalance;
      _transactions
        ..clear()
        ..addAll(previousTransactions);
      rethrow;
    }
    notifyListeners();
    if (amount > 0) {
      final source = switch (category) {
        'streak' => 'magkakasunod na araw ng pag-aaral',
        'quiz' => 'pagsusulit',
        'reading' => 'pagbabasa',
        _ => category,
      };
      AppFeedback.showPilakReward(
        'Nakuha mo ang $amount Pilak mula sa $source.',
      );
    }
  }

  Future<File> exportMaterial(String productId) async {
    await initialize();
    final product = pilakProductById(productId);
    if (product == null || product.category != PilakProductCategory.material) {
      throw ArgumentError.value(productId, 'productId', 'Hindi ito materyal.');
    }
    final assetPath = product.assetPath;
    if (assetPath == null) {
      throw StateError('Walang kasamang talaksan ang materyal na ito.');
    }

    final bytes = await rootBundle.load(assetPath);
    final directory = await getApplicationDocumentsDirectory();
    final exportDirectory = Directory(path.join(directory.path, 'marketplace'));
    await exportDirectory.create(recursive: true);
    final file = File(
      path.join(exportDirectory.path, path.basename(assetPath)),
    );
    await file.writeAsBytes(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      flush: true,
    );
    return file;
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
