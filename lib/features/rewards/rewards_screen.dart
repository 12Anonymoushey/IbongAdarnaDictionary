import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/pilak_icon.dart';
import '../../widgets/staggered_card_entrance.dart';
import '../pilak/pilak_marketplace_screen.dart';
import '../pilak/pilak_service.dart';
import '../../services/app_feedback.dart';
import '../../services/delta_sync_service.dart';

const _marketplaceIconHeroTag = 'rewards_marketplace_icon';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  late Future<List<Map<String, Object?>>> _rewards;
  late Future<Map<String, Object?>> _stats;
  late Future<void> _pilakInitialization;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _pilakInitialization = PilakService.instance.initialize();
    _rewards = _loadRewards();
    _stats = DatabaseHelper.instance.getGrowthStats();
  }

  Future<List<Map<String, Object?>>> _loadRewards() async {
    await _pilakInitialization;
    final service = PilakService.instance;
    return DatabaseHelper.instance.getRewards(
      streakDays: service.streakDays,
      readingMinutes: service.totalReadingMinutes,
    );
  }

  Future<void> _refresh() async {
    await DeltaSyncService.instance.syncFromPull();
    setState(_reload);
    try {
      await Future.wait<void>([
        _pilakInitialization,
        _stats.then<void>((_) {}),
        _rewards.then<void>((_) {}),
      ]);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hindi na-refresh ang mga gantimpala: $error')),
      );
    }
  }

  Widget _buildMessageView(Widget message) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        children: [
          SizedBox(
            height: constraints.maxHeight,
            child: Center(child: message),
          ),
        ],
      ),
    );
  }

  String _rewardCategory(String metric) => switch (metric) {
    'streak' => 'Sunod-sunod na Araw',
    'saved_words' || 'discovered_words' => 'Mga Salita',
    'quiz_count' || 'perfect_first_try' => 'Mga Pagsusulit',
    'reading_minutes' => 'Pagbabasa',
    _ => 'Mga Gawain',
  };

  void _openMarketplace() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) =>
            const AdarnaImageBackground(child: _MarketplaceRoute()),
      ),
    );
  }

  void _showStreakInfo(BuildContext context, PilakService service) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 380,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.82,
          ),
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(24),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Gabay sa sunod-sunod na araw',
                          style: Theme.of(dialogContext).textTheme.titleLarge
                              ?.copyWith(
                                color: AppColors.sapphire,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Isara ang gabay',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    'Kasalukuyan: ${service.streakDays} araw',
                    style: Theme.of(dialogContext).textTheme.titleMedium
                        ?.copyWith(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Mga antas ng apoy',
                    style: Theme.of(dialogContext).textTheme.titleSmall
                        ?.copyWith(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  _streakInfoRow(
                    color: Colors.blueGrey,
                    title: 'Araw 0',
                    description:
                        'Mahinang baga kapag walang kasalukuyang streak.',
                  ),
                  _streakInfoRow(
                    color: const Color(0xFFFF8A00),
                    title: 'Araw 1–2',
                    description: 'Nagsisimulang umalab ang kahel na apoy.',
                  ),
                  _streakInfoRow(
                    color: const Color(0xFFFFB703),
                    title: 'Araw 3–6',
                    description: 'Lumalaki at umiinit ang apoy; may gintong ubod sa Araw 3.',
                  ),
                  _streakInfoRow(
                    color: const Color(0xFFFFD166),
                    title: 'Araw 7–13',
                    description:
                        'Mas matingkad ang apoy at may mga kislap sa Araw 7.',
                  ),
                  _streakInfoRow(
                    color: const Color(0xFFFFF3B0),
                    title: 'Araw 14–29',
                    description: 'Patuloy na lumalakas ang gintong ningning; pinakamataas na ang araw-araw na Pilak.',
                  ),
                  _streakInfoRow(
                    color: AppColors.gold,
                    title: 'Araw 30 pataas',
                    description: 'Umaabot sa ningning ng Adarna at nananatili sa pinakamataas na antas.',
                  ),
                  const Divider(height: 24),
                  Text(
                    'Pagbilang at pag-reset',
                    style: Theme.of(dialogContext).textTheme.titleSmall
                        ?.copyWith(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Naitatala ang isang pagpasok bawat lokal na araw sa unang pagbukas ng app. Kung lumipas ang isang buong araw na hindi ka nagbukas ng app, magiging Araw 1 muli ang streak sa susunod na pagpasok.',
                    style: TextStyle(color: AppColors.midnight, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Kung aktibo ang Pangligtas sa Sunod-sunod na Araw, mapananatili nito ang streak kapag may nalaktawang araw. Aktibo ito nang 24 oras.',
                    style: TextStyle(color: AppColors.midnight, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Gantimpala: 15 Pilak sa Araw 1, dagdag na 5 Pilak bawat araw hanggang 80 Pilak sa Araw 14. Mananatili sa 80 Pilak bawat araw pagkatapos nito. May mga sagisag sa Araw 3, 7, at 30.',
                    style: TextStyle(color: AppColors.midnight, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _streakInfoRow({
    required Color color,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.local_fire_department_rounded,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.sapphire,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Sunod-sunod na Araw'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Buksan ang Pamilihan',
            onPressed: _openMarketplace,
            icon: const Hero(
              tag: _marketplaceIconHeroTag,
              child: Icon(Icons.storefront_outlined),
            ),
          ),
        ],
      ),
      body: MagneticRefreshIndicator(
        onRefresh: _refresh,
        child: _buildRewardsTab(),
      ),
    );
  }

  Widget _buildRewardsTab() {
    return FutureBuilder<void>(
      future: _pilakInitialization,
      builder: (context, pilakSnapshot) {
        if (pilakSnapshot.hasError) {
          return _buildMessageView(
            Text('Hindi mabuksan ang balanse ng Pilak: ${pilakSnapshot.error}'),
          );
        }
        if (pilakSnapshot.connectionState != ConnectionState.done) {
          return _buildMessageView(
            const Center(child: CircularProgressIndicator()),
          );
        }
        return FutureBuilder<Map<String, Object?>>(
          future: _stats,
          builder: (context, statsSnapshot) {
            if (statsSnapshot.hasError) {
              return _buildMessageView(
                Text(
                  'Hindi mabuksan ang mga gantimpala: ${statsSnapshot.error}',
                ),
              );
            }
            if (!statsSnapshot.hasData) {
              return _buildMessageView(
                const Center(child: CircularProgressIndicator()),
              );
            }
            return FutureBuilder<List<Map<String, Object?>>>(
              future: _rewards,
              builder: (context, rewardSnapshot) {
                if (rewardSnapshot.hasError) {
                  return _buildMessageView(
                    Text(
                      'Hindi mabuksan ang mga gantimpala: ${rewardSnapshot.error}',
                    ),
                  );
                }
                if (!rewardSnapshot.hasData) {
                  return _buildMessageView(
                    const Center(child: CircularProgressIndicator()),
                  );
                }
                final rewards = rewardSnapshot.data!;
                final newlyUnlocked = DatabaseHelper.instance
                    .takeNewlyUnlockedRewards();
                if (newlyUnlocked.isNotEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) AppFeedback.showBadges(newlyUnlocked);
                  });
                }
                final unlockedCount = rewards
                    .where((reward) => reward['unlocked_at'] != null)
                    .length;
                final rewardsByCategory =
                    <String, List<Map<String, Object?>>>{};
                for (final reward in rewards) {
                  final category = _rewardCategory(
                    reward['metric'] as String? ?? '',
                  );
                  (rewardsByCategory[category] ??= []).add(reward);
                }
                return ListenableBuilder(
                  listenable: PilakService.instance,
                  builder: (context, _) {
                    final service = PilakService.instance;
                    final streak = service.streakDays;
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        FrostedGoldSurface(
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Stack(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    _StreakFlame(streakDays: streak),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$streak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .displaySmall
                                          ?.copyWith(
                                            color: AppColors.sapphire,
                                            fontSize: 52,
                                            height: 1,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    Text(
                                      'Araw na sunod-sunod',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: AppColors.sapphire,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 18),
                                    _buildWeeklyTracker(service),
                                    const SizedBox(height: 16),
                                    LinearProgressIndicator(
                                      value: streak == 0
                                          ? 0
                                          : ((streak - 1) % 7 + 1) / 7,
                                      minHeight: 8,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        '${7 - (streak % 7)} araw bago ang susunod na gantimpalang lingguhan',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                        textAlign: TextAlign.start,
                                      ),
                                    ),
                                    const Divider(height: 28),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('Mga gantimpala: $unlockedCount'),
                                        Text(
                                          'Balanse: ${service.balance} Pilak',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                PositionedDirectional(
                                  top: 0,
                                  start: 0,
                                  child: SizedBox.square(
                                    dimension: 40,
                                    child: FrostedGoldSurface(
                                      borderRadius: BorderRadius.circular(20),
                                      child: IconButton(
                                        tooltip: 'Impormasyon sa sunod-sunod na araw',
                                        onPressed: () =>
                                            _showStreakInfo(context, service),
                                        icon: const Icon(
                                          Icons.info_outline_rounded,
                                        ),
                                        style: IconButton.styleFrom(
                                          foregroundColor: AppColors.sapphire,
                                          padding: EdgeInsets.zero,
                                          minimumSize: const Size(40, 40),
                                          maximumSize: const Size(40, 40),
                                          shape: const CircleBorder(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final category in [
                          'Sunod-sunod na Araw',
                          'Mga Salita',
                          'Mga Pagsusulit',
                          'Pagbabasa',
                          'Mga Gawain',
                        ])
                          if (rewardsByCategory[category]
                              case final badges?) ...[
                            StaggeredCardEntrance(
                              key: ValueKey<String>(
                                'reward-category-$category',
                              ),
                              index: 0,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                                child: Text(
                                  category,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: const Color(0xFFFFF3B0),
                                        fontWeight: FontWeight.bold,
                                        shadows: const [
                                          Shadow(
                                            color: AppColors.midnight,
                                            blurRadius: 3,
                                            offset: Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                ),
                              ),
                            ),
                            for (var index = 0; index < badges.length; index++)
                              StaggeredCardEntrance(
                                key: ValueKey<Object?>(badges[index]['id']),
                                index: (index % 5) + 1,
                                child: _RewardCard(
                                  reward: badges[index],
                                  unlocked:
                                      badges[index]['unlocked_at'] != null,
                                ),
                              ),
                          ],
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildWeeklyTracker(PilakService service) {
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final dates = [
      for (var daysAgo = 6; daysAgo >= 0; daysAgo--)
        startOfToday.subtract(Duration(days: daysAgo)),
    ];
    const weekdayLabels = ['Lu', 'Ma', 'Mi', 'Hu', 'Bi', 'Sa', 'Li'];

    return Row(
      children: [
        for (final date in dates)
          Expanded(
            child: Column(
              children: [
                Text(
                  weekdayLabels[date.weekday - 1],
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: service.hasLoggedInOn(date)
                        ? AppColors.gold
                        : Colors.white.withValues(alpha: 0.62),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Icon(
                    service.hasLoggedInOn(date)
                        ? Icons.check
                        : Icons.local_fire_department_outlined,
                    size: 17,
                    color: AppColors.sapphire,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${date.day}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MarketplaceRoute extends StatelessWidget {
  const _MarketplaceRoute();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        toolbarHeight: 132,
        titleSpacing: 8,
        leading: FrostedGoldBackButton(
          onPressed: () {
            Navigator.maybePop(context);
          },
        ),
        title: Row(
          children: [
            const Hero(
              tag: _marketplaceIconHeroTag,
              child: Icon(Icons.storefront, size: 32, color: AppColors.gold),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pamilihan',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.sapphire,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'I-personalisa ang iyong pag-aaral',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.sapphire,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Pumili ng bagong anyo para sa TalaAdarna gamit ang Pilak.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.sapphire),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        flexibleSpace: const FrostedAppBarBackground(wavyBottomBorder: true),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ListenableBuilder(
                listenable: PilakService.instance,
                builder: (context, _) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFE08A), AppColors.gold],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 5,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PilakIcon(size: 19),
                      const SizedBox(width: 5),
                      Text(
                        '${PilakService.instance.balance}',
                        style: const TextStyle(
                          color: AppColors.sapphire,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: const PilakMarketplaceScreen(),
    );
  }
}

class _StreakFlame extends StatefulWidget {
  const _StreakFlame({required this.streakDays});

  final int streakDays;

  @override
  State<_StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<_StreakFlame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _swayController;

  @override
  void initState() {
    super.initState();
    _swayController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _swayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: 180,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: widget.streakDays.toDouble()),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, animatedStreak, _) {
            final level = animatedStreak.clamp(0, 30).toDouble();
            final progress = level / 30;
            final colors = level == 0
                ? [Colors.blueGrey.shade300, Colors.blueGrey.shade600]
                : [
                    Color.lerp(
                      const Color(0xFFD62828),
                      const Color(0xFF8C6223),
                      progress,
                    )!,
                    Color.lerp(
                      const Color(0xFFFF7B00),
                      AppColors.gold,
                      progress,
                    )!,
                    Color.lerp(
                      const Color(0xFFFFD166),
                      const Color(0xFFFFF3B0),
                      progress,
                    )!,
                  ];
            final size = 126 + level * 0.8;
            final glow = Color.lerp(
              const Color(0xFFFF7B00),
              const Color(0xFFFFF3B0),
              progress,
            )!;
            final milestone = const [
              3,
              7,
              14,
              30,
            ].any((day) => (level - day).abs() < 0.45);

            return AnimatedBuilder(
              animation: _swayController,
              builder: (context, _) {
                final sway = math.sin(_swayController.value * math.pi * 2);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (level >= 30)
                      Container(
                        width: 166,
                        height: 166,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.62),
                            width: 1.5,
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(sway * 3, 0),
                      child: Transform.rotate(
                        angle: sway * 0.075,
                        alignment: Alignment.bottomCenter,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: size * 1.2,
                              height: size * 1.2,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    glow.withValues(
                                      alpha: level == 0
                                          ? 0
                                          : 0.12 + progress * 0.12,
                                    ),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (bounds) => LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: colors,
                              ).createShader(bounds),
                              child: Icon(
                                Icons.local_fire_department_rounded,
                                size: size,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (milestone)
                      const Positioned(
                        top: 16,
                        right: 18,
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.gold,
                          size: 18,
                        ),
                      ),
                    if (level >= 30)
                      const Positioned(
                        top: 25,
                        left: 18,
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFFFD166),
                          size: 14,
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.reward, required this.unlocked});

  final Map<String, Object?> reward;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final title = reward['title'] as String? ?? 'Gantimpala';
    final description = reward['description'] as String? ?? '';
    final threshold = reward['threshold'] as int? ?? 0;
    final currentValue = reward['current_value'] as int? ?? 0;
    final metric = reward['metric'] as String? ?? '';
    final achievementIcon = switch (metric) {
      'streak' => Icons.local_fire_department_rounded,
      'saved_words' => Icons.bookmark_rounded,
      'discovered_words' => Icons.travel_explore_rounded,
      'quiz_count' => Icons.quiz_rounded,
      'perfect_first_try' => Icons.auto_awesome_rounded,
      'reading_minutes' => Icons.menu_book_rounded,
      'total_score' => Icons.military_tech_rounded,
      _ => Icons.emoji_events_rounded,
    };
    final progress = threshold == 0
        ? 0.0
        : (currentValue / threshold).clamp(0.0, 1.0).toDouble();
    final displayedValue = math.min(currentValue, threshold);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FrostedGoldSurface(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: unlocked
              ? const Color(0xFFFFF1C2).withValues(alpha: 0.88)
              : const Color(0xFFE2E8F0).withValues(alpha: 0.78),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: unlocked
                      ? AppColors.gold.withValues(alpha: 0.48)
                      : AppColors.sapphire.withValues(alpha: 0.1),
                  child: Icon(
                    achievementIcon,
                    color: unlocked ? AppColors.darkBrown : AppColors.mutedText,
                  ),
                ),
                title: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.darkBrown,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  description,
                  style: const TextStyle(color: AppColors.mutedText),
                ),
                trailing: Icon(
                  unlocked ? Icons.check_circle : Icons.lock_outline_rounded,
                  color: unlocked ? AppColors.success : AppColors.mutedText,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                        color: unlocked ? AppColors.gold : AppColors.sapphire,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$displayedValue / $threshold',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
