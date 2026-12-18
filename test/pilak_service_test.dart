import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dictionary/features/pilak/pilak_product.dart';
import 'package:dictionary/features/pilak/pilak_service.dart';

void main() {
  test('currency formulas follow the requested integer math', () {
    expect(calculateQuizPilak(100, 0), 100);
    expect(calculateQuizPilak(100, 1), 67);
    expect(calculateQuizPilak(100, 3), 1);
    expect(calculateQuizPilak(100, 4), 0);
    expect(calculateQuizPilak(5, 1), 3);
    expect(calculateQuizPilak(5, 2), 1);
    expect(calculateQuizPilak(5, 3), 1);
    expect(calculateQuizPilak(5, 4), 0);
    expect(calculateQuizPilak(0, 3), 0);
    expect(calculateAdarnaQuizPilak(100, 1, adarnaModeEnabled: true), 134);
    expect(calculateAdarnaQuizPilak(100, 1, adarnaModeEnabled: false), 67);
    expect(calculateReadingPilak(0), 0);
    expect(calculateReadingPilak(1), 15);
    expect(calculateDailyStreakPilak(0), 10);
    expect(calculateDailyStreakPilak(1), 15);
    expect(calculateDailyStreakPilak(14), 80);
    expect(calculateDailyStreakPilak(30), 80);
    expect(() => calculateQuizPilak(-1, 0), throwsArgumentError);
    expect(() => calculateReadingPilak(-1), throwsArgumentError);
    expect(
      shouldEarnAdarnaHeart(score: 3, maxScore: 4, firstTry: true),
      isTrue,
    );
    expect(
      shouldEarnAdarnaHeart(score: 2, maxScore: 4, firstTry: true),
      isFalse,
    );
    expect(
      shouldEarnAdarnaHeart(score: 4, maxScore: 4, firstTry: false),
      isFalse,
    );
  });

  test('marketplace contains 30 products and only themes cost Pilak', () {
    expect(pilakProducts, hasLength(30));
    expect(pilakProducts.map((product) => product.id).toSet(), hasLength(30));
    expect(
      pilakProducts.where(
        (product) => product.category == PilakProductCategory.theme,
      ),
      hasLength(10),
    );
    expect(
      pilakProducts.where(
        (product) => product.category == PilakProductCategory.feature,
      ),
      hasLength(10),
    );
    expect(
      pilakProducts.where(
        (product) => product.category == PilakProductCategory.material,
      ),
      hasLength(10),
    );
    expect(
      pilakProducts
          .where((product) => product.category != PilakProductCategory.theme)
          .every((product) => product.price == 0),
      isTrue,
    );
    expect(pilakProductById('teacher_answer_keys')?.price, 0);
  });

  test(
    'purchases serialize balance and items without equipping themes',
    () async {
      SharedPreferences.setMockInitialValues({
        'pilak_economy_state': jsonEncode({
          'balance': 6000,
          'purchasedItemIds': <String>[],
          'streakDays': 0,
          'quizDecayResetCredits': 0,
        }),
      });

      final service = PilakService.instance;
      await service.initialize();
      expect(service.owns('custom_quiz_architect'), isTrue);
      expect(service.owns('teacher_answer_keys'), isTrue);
      expect(service.adarnaHearts, 3);
      await service.setAdarnaModeEnabled(true);
      final heartUseTime = DateTime.now();
      await service.spendAdarnaHeartForWord(at: heartUseTime);
      await service.spendAdarnaHeartForWord(at: heartUseTime);
      await service.spendAdarnaHeartForWord(at: heartUseTime);
      expect(service.adarnaHearts, 0);
      expect(service.adarnaModeEnabled, isFalse);
      await service.spendAdarnaHeartForWord(
        at: heartUseTime.add(const Duration(minutes: 1)),
      );
      expect(service.adarnaHearts, 0);
      await service.refreshAdarnaHeartRecovery(
        at: heartUseTime.add(PilakService.adarnaHeartRecoveryInterval),
      );
      expect(service.adarnaHearts, 1);
      await service.setAdarnaModeEnabled(true);
      await service.spendAdarnaHeartForWord(
        at: heartUseTime.add(
          PilakService.adarnaHeartRecoveryInterval + const Duration(minutes: 1),
        ),
      );
      expect(service.adarnaHearts, 0);
      expect(service.adarnaModeEnabled, isFalse);
      expect(await service.purchase('theme_armenya_forest'), isTrue);
      expect(service.balance, 5700);
      expect(service.activeThemeId, isNull);
      expect(service.owns('theme_armenya_forest'), isTrue);
      expect(await service.purchase('theme_armenya_forest'), isFalse);
      expect(await service.activateTheme('theme_armenya_forest'), isTrue);
      expect(service.activeThemeId, 'armenya_forest');
      expect(await service.activateDefaultTheme(), isTrue);
      expect(service.activeThemeId, isNull);

      final firstLogin = DateTime(2026, 1, 1, 10);
      expect(await service.recordDailyLogin(at: firstLogin), 15);
      expect(await service.recordDailyLogin(at: firstLogin), 0);
      expect(
        await service.recordDailyLogin(
          at: firstLogin.add(const Duration(days: 1)),
        ),
        20,
      );
      expect(service.streakDays, 2);
      expect(await service.purchase('streak_freeze'), isTrue);
      expect(await service.purchase('quiz_decay_reset'), isTrue);
      expect(service.quizDecayResetCredits, 1);
      expect(await service.rewardActiveReading(1), 15);
      expect(await service.rewardActiveReading(1), 8);

      final preferences = await SharedPreferences.getInstance();
      final state = jsonDecode(
        preferences.getString('pilak_economy_state')!,
      ) as Map<String, dynamic>;
      expect(state['balance'], 5758);
      expect(state['purchasedItemIds'], [
        'quiz_decay_reset',
        'streak_freeze',
        'theme_armenya_forest',
      ]);
      expect(state['activeThemeId'], isNull);
      expect(state['streakDays'], 2);
      expect(state['quizDecayResetCredits'], 1);
      expect(state['readingMinutesToday'], 2);
      expect(state['adarnaModeEnabled'], isFalse);
      expect(state['adarnaHearts'], 0);
      expect(state['adarnaHeartRecoveryAt'], isNotNull);
      expect(state['pilakTransactions'], isNotEmpty);
      expect(state['readingHistory'], isA<Map<String, dynamic>>());
      expect(state['loginHistory'], ['2026-01-01', '2026-01-02']);
      expect(state['longestStreak'], 2);

      await service.restoreAdarnaHeartsForTesting();
      await service.setBalanceForTesting(12345);
      expect(service.adarnaHearts, 3);
      expect(service.balance, 12345);
      final developerState = jsonDecode(
        preferences.getString('pilak_economy_state')!,
      ) as Map<String, dynamic>;
      expect(developerState['adarnaHearts'], 3);
      expect(developerState['balance'], 12345);
    },
  );
}
