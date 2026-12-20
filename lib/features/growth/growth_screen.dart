import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../services/delta_sync_service.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/pilak_icon.dart';
import 'analytics_service.dart';

class GrowthScreen extends StatefulWidget {
  const GrowthScreen({super.key});

  @override
  State<GrowthScreen> createState() => _GrowthScreenState();
}

class _GrowthScreenState extends State<GrowthScreen> {
  late Future<GrowthAnalytics> _analytics;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _analytics = AnalyticsService.instance.load();

  Future<void> _refresh() async {
    await DeltaSyncService.instance.syncFromPull();
    setState(_reload);
    try {
      await _analytics;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hindi na-refresh ang pag-unlad: $error')),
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

  void _showGuidancePopup(String guidance) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Gabay sa pag-unlad'),
        content: Text(guidance),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Isara'),
          ),
        ],
      ),
    );
  }

  Future<void> _showGrowthGuidance() async {
    try {
      final analytics = await _analytics;
      if (mounted) _showGuidancePopup(analytics.generalInference);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hindi mabuksan ang gabay sa pag-unlad: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Pag-unlad'),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Gabay sa pag-unlad',
          style: IconButton.styleFrom(
            foregroundColor: const Color(0xFFFFF8E7),
            backgroundColor: AppColors.sapphire.withValues(alpha: 0.72),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.8)),
            shape: const CircleBorder(),
          ),
          onPressed: _showGrowthGuidance,
          icon: const Icon(Icons.info_outline),
        ),
      ),
      body: FutureBuilder<GrowthAnalytics>(
        future: _analytics,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildMessageView(
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Hindi mabuksan ang pagsusuri ng pag-unlad: ${snapshot.error}',
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return _buildMessageView(
              const Center(child: CircularProgressIndicator()),
            );
          }
          final analytics = snapshot.data!;
          return DefaultTabController(
            length: 2,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.midnight.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.72),
                      ),
                    ),
                    child: const TabBar(
                      labelColor: Color(0xFFFFF8E7),
                      unselectedLabelColor: Color(0xFFFFD978),
                      labelPadding: EdgeInsets.symmetric(horizontal: 4),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                      unselectedLabelStyle: TextStyle(
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                      indicatorColor: AppColors.gold,
                      tabs: [
                        Tab(text: 'Mga Pagsusulit'),
                        Tab(text: 'Pagbasa at mga Gawain'),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      MagneticRefreshIndicator(
                        onRefresh: _refresh,
                        child: _QuizAnalytics(analytics: analytics),
                      ),
                      MagneticRefreshIndicator(
                        onRefresh: _refresh,
                        child: _ReadingAnalytics(analytics: analytics),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuizAnalytics extends StatelessWidget {
  const _QuizAnalytics({required this.analytics});

  final GrowthAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final labels = _lastSevenLabels();
    final maxScore = _safeMax(analytics.quizScoresLastSevenDays);
    final maxPilak = mathMaxInt(analytics.quizPilakByWeek);
    final maxDecay = _safeMax(analytics.decayPilakByAttempt);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _SummaryRow(
          items: [
            _SummaryData(
              'Karaniwang iskor',
              '${(analytics.averageQuizScore * 100).round()}%',
              const Icon(Icons.track_changes),
            ),
            _SummaryData(
              'Mga pagsusulit',
              '${analytics.quizCount}',
              const Icon(Icons.quiz_outlined),
            ),
          ],
        ),
        _AnalyticsCard(
          title: 'Kamakailang pagganap',
          inference: analytics.quizInference,
          chart: LineChart(
            LineChartData(
              minX: 0,
              maxX: 6,
              minY: 0,
              maxY: maxScore,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: labels,
                leftSuffix: '%',
                maxY: maxScore,
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var index = 0; index < 7; index++)
                      FlSpot(
                        index.toDouble(),
                        analytics.quizScoresLastSevenDays[index],
                      ),
                  ],
                  isCurved: true,
                  color: primary,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: primary.withValues(alpha: 0.12),
                  ),
                ),
              ],
            ),
          ),
        ),
        _AnalyticsCard(
          title: 'Pagkadalubhasa sa kabanata',
          inference: 'Itinatampok ng mabababang karaniwang iskor ang mga kabanatang dapat balikan.',
          chart: BarChart(
            BarChartData(
              maxY: 100,
              minY: 0,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: analytics.chapterRangeLabels,
                leftSuffix: '%',
                maxY: 100,
              ),
              barGroups: [
                for (var index = 0; index < 5; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: analytics.chapterRangeAverages[index],
                        color: analytics.chapterRangeAverages[index] < 60
                            ? theme.colorScheme.error
                            : primary,
                        width: 22,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        _AnalyticsCard(
          title: 'Katumpakan ng mga sagot',
          inference:
              'Batay sa mga sagot na naitala sa natapos na mga pagsusulit.',
          chart: _AccuracyPie(analytics: analytics),
          legend: const ['Tama', 'Mali'],
          colors: [primary, theme.colorScheme.error],
        ),
        _AnalyticsCard(
          title: 'Pilak mula sa mga pagsusulit',
          inference: 'Paghahambing ng mga gantimpalang nakuha sa nakaraang dalawang linggo.',
          chart: BarChart(
            BarChartData(
              maxY: maxPilak.toDouble(),
              minY: 0,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: const ['Nakaraang linggo', 'Linggong ito'],
                leftSuffix: '',
                maxY: maxPilak.toDouble(),
              ),
              barGroups: [
                for (var index = 0; index < 2; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: analytics.quizPilakByWeek[index].toDouble(),
                        color: index == 0 ? secondary : primary,
                        width: 36,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          legend: const ['Pilak sa pagsusulit'],
          colors: [primary],
        ),
        _AnalyticsCard(
          title: 'Pagbawas ng Pilak sa mga ulit na pagsagot',
          inference: 'Binabawasan ng pormula ng pagsusulit ang gantimpala sa bawat ulit; wala nang makukuha sa ikaapat na pagsagot.',
          chart: LineChart(
            LineChartData(
              minX: 0,
              maxX: 3,
              minY: 0,
              maxY: maxDecay,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: const ['Una', 'Ikalawa', 'Ikatlo', 'Ikaapat pataas'],
                leftSuffix: '',
                maxY: maxDecay,
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var index = 0; index < 4; index++)
                      FlSpot(
                        index.toDouble(),
                        analytics.decayPilakByAttempt[index],
                      ),
                  ],
                  isCurved: false,
                  color: secondary,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                ),
              ],
            ),
          ),
          legend: const ['Karaniwang Pilak'],
          colors: [secondary],
        ),
      ],
    );
  }
}

class _ReadingAnalytics extends StatelessWidget {
  const _ReadingAnalytics({required this.analytics});

  final GrowthAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final labels = _lastSevenLabels();
    final maxMinutes = _safeMax(analytics.readingMinutesLastSevenDays);
    final maxSearches = analytics.searchVolumeLastSevenDays.fold<int>(
      1,
      (a, b) => a > b ? a : b,
    );
    final maxStreak = mathMaxInt([
      analytics.longestStreak,
      analytics.currentStreak,
    ]).toDouble();
    final maxBalance = _safeMax(analytics.pilakBalanceLastThirtyDays);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _SummaryRow(
          items: [
            _SummaryData(
              'Minuto ng pagbabasa',
              '${analytics.totalReadingMinutes}',
              const Icon(Icons.menu_book_outlined),
            ),
            _SummaryData(
              'Balanse ng Pilak',
              '${analytics.currentBalance}',
              const PilakIcon(),
            ),
          ],
        ),
        _AnalyticsCard(
          title: 'Oras ng aktuwal na pagbabasa',
          inference: analytics.hasReadingTimer ? analytics.readingInference : 'Wala pang nakakabit na panukat ng oras sa pagbabasa; mapupunan ang tsart kapag naitala na ang mga minuto ng pagbabasa.',
          chart: LineChart(
            LineChartData(
              minX: 0,
              maxX: 6,
              minY: 0,
              maxY: maxMinutes,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: labels,
                leftSuffix: ' min',
                maxY: maxMinutes,
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var index = 0; index < 7; index++)
                      FlSpot(
                        index.toDouble(),
                        analytics.readingMinutesLastSevenDays[index],
                      ),
                  ],
                  isCurved: true,
                  color: primary,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    color: primary.withValues(alpha: 0.12),
                  ),
                ),
              ],
            ),
          ),
          legend: const ['Mga minuto'],
          colors: [primary],
        ),
        _AnalyticsCard(
          title: 'Dami ng paghahanap ng mga salita',
          inference: analytics.readingInference,
          chart: BarChart(
            BarChartData(
              maxY: maxSearches.toDouble(),
              minY: 0,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: labels,
                leftSuffix: '',
                maxY: maxSearches.toDouble(),
              ),
              barGroups: [
                for (var index = 0; index < 7; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: analytics.searchVolumeLastSevenDays[index]
                            .toDouble(),
                        color: primary,
                        width: 18,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          legend: const ['Natatanging salitang hinanap'],
          colors: [primary],
        ),
        _AnalyticsCard(
          title: 'Paghahati ng oras',
          inference: 'Tantiyang batay sa mga pangyayari (paghahanap sa talahuluganan, pagtatapos ng pagsusulit, at pagbili); hindi nasusukat ang tagal sa lahat ng bahagi.',
          chart: _DistributionPie(analytics: analytics),
          legend: const ['Talahuluganan', 'Mga pagsusulit', 'Pamilihan'],
          colors: [primary, secondary, theme.colorScheme.tertiary],
        ),
        _AnalyticsCard(
          title: 'Kasaysayan ng sunod-sunod na pagpasok',
          inference: 'Ihambing ang kasalukuyang sunod-sunod na pagpasok sa pinakamahaba mong naitala.',
          chart: BarChart(
            BarChartData(
              maxY: maxStreak * 1.15,
              minY: 0,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: const ['Kasalukuyan', 'Pinakamahaba'],
                leftSuffix: '',
                maxY: maxStreak * 1.15,
              ),
              barGroups: [
                for (var index = 0; index < 2; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: index == 0
                            ? analytics.currentStreak.toDouble()
                            : analytics.longestStreak.toDouble(),
                        color: index == 0 ? primary : secondary,
                        width: 32,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          legend: const [
            'Kasalukuyang sunod-sunod',
            'Pinakamahabang sunod-sunod',
          ],
          colors: [primary, secondary],
        ),
        _SummaryRow(
          items: [
            _SummaryData(
              'Kasalukuyang sunod-sunod',
              '${analytics.currentStreak} araw',
              const Icon(Icons.local_fire_department),
            ),
            _SummaryData(
              'Pinakamahabang sunod-sunod',
              '${analytics.longestStreak} araw',
              const Icon(Icons.emoji_events_outlined),
            ),
          ],
        ),
        _AnalyticsCard(
          title: 'Kabuuang naipong Pilak',
          inference: 'Naitatala ang kasaysayan ng balanse mula sa mga bagong galaw ng Pilak; hindi na mabubuo muli ang mga naunang galaw.',
          chart: LineChart(
            LineChartData(
              minX: 0,
              maxX: 29,
              minY: 0,
              maxY: maxBalance,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: _axisTitles(
                labels: _lastThirtyLabels(),
                leftSuffix: '',
                maxY: maxBalance,
                interval: 7,
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (
                      var index = 0;
                      index < analytics.pilakBalanceLastThirtyDays.length;
                      index++
                    )
                      FlSpot(
                        index.toDouble(),
                        analytics.pilakBalanceLastThirtyDays[index],
                      ),
                  ],
                  isCurved: true,
                  color: secondary,
                  barWidth: 3,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: secondary.withValues(alpha: 0.16),
                  ),
                ),
              ],
            ),
          ),
          legend: const ['Balanse ng Pilak'],
          colors: [secondary],
        ),
      ],
    );
  }
}

class _AnalyticsCard extends StatelessWidget {
  const _AnalyticsCard({
    required this.title,
    required this.inference,
    required this.chart,
    this.legend,
    this.colors,
  });

  final String title;
  final String inference;
  final Widget chart;
  final List<String>? legend;
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 2,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.gold, width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            inference,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          AspectRatio(aspectRatio: 1.65, child: chart),
          if (legend != null && colors != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (var index = 0; index < legend!.length; index++)
                  _LegendItem(label: legend![index], color: colors![index]),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class _SummaryData {
  const _SummaryData(this.title, this.value, this.icon);

  final String title;
  final String value;
  final Widget icon;
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.items});

  final List<_SummaryData> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.gold, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                      child: items[index].icon,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      items[index].title,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index].value,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _AccuracyPie extends StatelessWidget {
  const _AccuracyPie({required this.analytics});

  final GrowthAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final correct = analytics.correctAnswers.toDouble();
    final incorrect = analytics.incorrectAnswers.toDouble();
    final total = correct + incorrect;
    return Stack(
      alignment: Alignment.center,
      children: [
        PieChart(
          PieChartData(
            sectionsSpace: 3,
            centerSpaceRadius: 42,
            sections: total == 0
                ? [
                    PieChartSectionData(
                      value: 1,
                      color: Theme.of(context).colorScheme.outlineVariant,
                      title: '',
                      radius: 32,
                    ),
                  ]
                : [
                    PieChartSectionData(
                      value: correct,
                      color: Theme.of(context).colorScheme.primary,
                      title: '${(correct / total * 100).round()}%',
                      radius: 32,
                    ),
                    PieChartSectionData(
                      value: incorrect,
                      color: Theme.of(context).colorScheme.error,
                      title: '${(incorrect / total * 100).round()}%',
                      radius: 32,
                    ),
                  ],
          ),
        ),
        if (total == 0)
          const Text(
            'Wala pang datos ng pagsusulit',
            textAlign: TextAlign.center,
          )
        else
          Text(
            '$correctAnswersLabel\nmga sagot',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  String get correctAnswersLabel =>
      '${analytics.correctAnswers + analytics.incorrectAnswers}';
}

class _DistributionPie extends StatelessWidget {
  const _DistributionPie({required this.analytics});

  final GrowthAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final values = analytics.activityDistribution;
    final total = values.fold<int>(0, (a, b) => a + b);
    final colors = [
      Theme.of(context).colorScheme.primary,
      Theme.of(context).colorScheme.secondary,
      Theme.of(context).colorScheme.tertiary,
    ];
    return Stack(
      alignment: Alignment.center,
      children: [
        PieChart(
          PieChartData(
            sectionsSpace: 3,
            centerSpaceRadius: 42,
            sections: total == 0
                ? [
                    PieChartSectionData(
                      value: 1,
                      color: Theme.of(context).colorScheme.outlineVariant,
                      title: '',
                      radius: 32,
                    ),
                  ]
                : [
                    for (var index = 0; index < values.length; index++)
                      if (values[index] > 0)
                        PieChartSectionData(
                          value: values[index].toDouble(),
                          color: colors[index],
                          title: '${(values[index] / total * 100).round()}%',
                          radius: 32,
                        ),
                  ],
          ),
        ),
        if (total == 0) const Text('Wala pang nagagawang gawain'),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: 10),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

FlTitlesData _axisTitles({
  required List<String> labels,
  required String leftSuffix,
  required double maxY,
  double? interval,
}) {
  final safeInterval = interval ?? (maxY <= 10 ? 2 : maxY / 4);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 38,
        interval: safeInterval,
        getTitlesWidget: (value, meta) => SideTitleWidget(
          meta: meta,
          child: Text(
            '${value.round()}$leftSuffix',
            style: const TextStyle(fontSize: 10),
          ),
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 30,
        interval: labels.length > 10 ? 7 : 1,
        getTitlesWidget: (value, meta) {
          final index = value.toInt();
          if (index < 0 || index >= labels.length) {
            return const SizedBox.shrink();
          }
          return SideTitleWidget(
            meta: meta,
            child: Text(
              labels[index],
              style: const TextStyle(fontSize: 9),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    ),
  );
}

List<String> _lastSevenLabels() {
  final today = DateTime.now();
  return List.generate(7, (index) {
    final day = today.subtract(Duration(days: 6 - index));
    return '${day.month}/${day.day}';
  });
}

List<String> _lastThirtyLabels() {
  final today = DateTime.now();
  return List.generate(30, (index) {
    if (index % 7 != 0 && index != 29) return '';
    final day = today.subtract(Duration(days: 29 - index));
    return '${day.month}/${day.day}';
  });
}

double _safeMax(List<double> values) {
  final maximum = values.fold<double>(1, (a, b) => a > b ? a : b);
  return maximum == 0 ? 1 : maximum * 1.15;
}

int mathMaxInt(List<int> values) =>
    values.fold<int>(1, (a, b) => a > b ? a : b);
