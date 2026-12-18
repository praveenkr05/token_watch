import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';
import 'package:token_watch/presentation/providers/analytics_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/cards/token_spend_velocity_card.dart';
import 'package:token_watch/presentation/widgets/cards/usage_summary_card.dart';
import 'package:token_watch/presentation/widgets/charts/trend_line_chart.dart';
import 'package:token_watch/presentation/widgets/charts/usage_bar_chart.dart';
import 'package:token_watch/presentation/widgets/common/empty_state.dart';
import 'package:token_watch/presentation/widgets/common/section_header.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Future<void> _pickCustomRange(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final earliest = DateTime(now.year - 1, now.month, now.day);
    final current = ref.read(analyticsNotifierProvider).dateRange;
    final clampedStart =
        current.start.isBefore(earliest) ? earliest : current.start;
    final clampedEnd = current.end.isAfter(todayEnd) ? todayEnd : current.end;
    final safeRange = DateTimeRange(
      start: clampedStart,
      end: clampedEnd.isBefore(clampedStart) ? clampedStart : clampedEnd,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: earliest,
      lastDate: todayEnd,
      initialDateRange: safeRange,
    );
    if (!context.mounted) return;
    if (picked != null) {
      await ref
          .read(analyticsNotifierProvider.notifier)
          .setPeriod(AnalyticsPeriod.custom, customRange: picked);
    }
  }

  Future<void> _showExportDialog(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(analyticsNotifierProvider.notifier);
    final csv = await notifier.exportCsv();
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export Usage History',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Copy your persisted usage history for this date range.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Copy as CSV'),
                subtitle: const Text('Comma-separated spreadsheet format'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: csv));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Usage history copied as CSV'),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.data_object_rounded),
                title: const Text('Copy as JSON'),
                subtitle: const Text('Structured JSON records'),
                onTap: () async {
                  final jsonStr = await notifier.exportJson();
                  await Clipboard.setData(ClipboardData(text: jsonStr));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Usage history copied as JSON'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final state = ref.watch(analyticsNotifierProvider);
    final summary = state.summary;
    final currency = ref.watch(settingsNotifierProvider).preferredCurrency;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            tooltip: 'Select custom date range',
            onPressed: () => _pickCustomRange(context, ref),
            icon: Icon(
              Icons.date_range_rounded,
              color: state.selectedPeriod == AnalyticsPeriod.custom
                  ? cs.primary
                  : null,
            ),
          ),
          IconButton(
            tooltip: 'Export usage history',
            onPressed:
                summary.hasData ? () => _showExportDialog(context, ref) : null,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(usageNotifierProvider.notifier).refreshAll();
          await ref.read(analyticsNotifierProvider.notifier).recompute();
        },
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            // Pill Period Bar (1D | 7D | 30D | 90D)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: cs.outline, width: 1),
              ),
              child: Row(
                children: [
                  for (final p in AnalyticsPeriod.values
                      .where((e) => e != AnalyticsPeriod.custom))
                    Expanded(
                      child: Tooltip(
                        message: 'Show ${p.label} telemetry',
                        child: GestureDetector(
                          onTap: () => ref
                              .read(analyticsNotifierProvider.notifier)
                              .setPeriod(p),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: state.selectedPeriod == p
                                  ? (theme.brightness == Brightness.dark
                                      ? AppColors.accentDark
                                      : AppColors.forestCard)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              p == AnalyticsPeriod.today ? '1D' : p.label,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: state.selectedPeriod == p
                                    ? (theme.brightness == Brightness.dark
                                        ? AppColors.forestCard
                                        : Colors.white)
                                    : cs.onSurfaceVariant,
                                fontWeight: state.selectedPeriod == p
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${TokenDateUtils.formatShortDate(state.dateRange.start)} – ${TokenDateUtils.formatShortDate(state.dateRange.end)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            if (summary.anomalyMessage != null) ...[
              TokenGlassCard(
                borderColor: AppColors.warning.withValues(alpha: 0.4),
                backgroundColor: AppColors.warning.withValues(alpha: 0.08),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 18,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        summary.anomalyMessage!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (summary.dailySeries.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                TokenSpendVelocityCard(summary: summary, currency: currency),
              ],
              const SizedBox(height: AppSpacing.md),
            ],

            if (!summary.hasData) ...[
              const SizedBox(height: AppSpacing.lg),
              const TokenEmptyState(
                icon: Icons.bar_chart_rounded,
                title: 'No usage data in range',
                subtitle: 'Sync a connected provider or widen the date range.',
              ),
            ] else ...[
              // Top Summary Cards (natural height, zero overflow)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: UsageSummaryCard(
                        label: 'Total Tokens',
                        value: TokenDateUtils.formatCompactTokens(
                          summary.totalTokens,
                        ),
                        subtitle: summary.periodDeltaPercent != null
                            ? '${summary.periodDeltaPercent! >= 0 ? '+' : ''}${summary.periodDeltaPercent!.toStringAsFixed(0)}% vs prior'
                            : null,
                        accentColor: cs.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: UsageSummaryCard(
                        label: 'Total Cost',
                        value: TokenDateUtils.formatCost(
                          summary.totalCost,
                          currency: currency,
                        ),
                        subtitle: summary.hasAuthoritativeCost
                            ? 'Provider billing'
                            : 'No cost reported',
                        accentColor: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: UsageSummaryCard(
                        label: 'In / Out',
                        value:
                            '${TokenDateUtils.formatCompactTokens(summary.inputTokens)} / ${TokenDateUtils.formatCompactTokens(summary.outputTokens)}',
                        subtitle: summary.cachedTokens > 0
                            ? '${TokenDateUtils.formatCompactTokens(summary.cachedTokens)} cached'
                            : null,
                        accentColor: AppColors.info,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: UsageSummaryCard(
                        label: 'Peak Day',
                        value: summary.peakDate != null
                            ? TokenDateUtils.formatShortDate(summary.peakDate!)
                            : 'N/A',
                        subtitle: summary.peakTokens > 0
                            ? '${TokenDateUtils.formatCompactTokens(summary.peakTokens)} tokens'
                            : null,
                        accentColor: AppColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              if (summary.dailySeries.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                TokenSpendVelocityCard(summary: summary, currency: currency),
              ],
              const SizedBox(height: AppSpacing.lg),

              // Usage Over Time
              const SectionHeader(
                title: 'Usage Over Time',
                subtitle: 'Aggregated from recorded daily snapshots',
              ),
              const SizedBox(height: AppSpacing.xs),
              TokenGlassCard(
                child: TrendLineChart(points: summary.dailySeries),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Provider Comparison
              const SectionHeader(
                title: 'Provider Comparison',
                subtitle: 'Total tokens per connected provider',
              ),
              const SizedBox(height: AppSpacing.xs),
              TokenGlassCard(
                child: UsageBarChart(data: summary.tokensByProvider),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Input vs Output Distribution
              if (summary.inputTokens > 0 || summary.outputTokens > 0) ...[
                const SectionHeader(title: 'Token Distribution'),
                const SizedBox(height: AppSpacing.xs),
                TokenGlassCard(
                  child: _TokenDistributionCard(
                    inputTokens: summary.inputTokens,
                    outputTokens: summary.outputTokens,
                    cachedTokens: summary.cachedTokens,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Model Breakdown
              if (summary.modelBreakdown.isNotEmpty) ...[
                const SectionHeader(title: 'Model Breakdown'),
                const SizedBox(height: AppSpacing.xs),
                TokenGlassCard(
                  child: Column(
                    children: [
                      for (int i = 0;
                          i < summary.modelBreakdown.entries.length;
                          i++) ...[
                        _ModelBreakdownRow(
                          model: summary.modelBreakdown.entries
                              .elementAt(i)
                              .value
                              .model,
                          tokens: summary.modelBreakdown.entries
                              .elementAt(i)
                              .value
                              .totalTokens,
                          totalTokens: summary.totalTokens,
                        ),
                        if (i < summary.modelBreakdown.length - 1)
                          const Divider(height: 16),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _TokenDistributionCard extends StatelessWidget {
  final int inputTokens;
  final int outputTokens;
  final int cachedTokens;

  const _TokenDistributionCard({
    required this.inputTokens,
    required this.outputTokens,
    required this.cachedTokens,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = inputTokens + outputTokens;
    if (total == 0) return const SizedBox.shrink();

    return Row(
      children: [
        SizedBox(
          width: 110,
          height: 110,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 28,
              sections: [
                PieChartSectionData(
                  value: inputTokens.toDouble(),
                  color: AppColors.chartSeries[0],
                  radius: 18,
                  showTitle: false,
                ),
                PieChartSectionData(
                  value: outputTokens.toDouble(),
                  color: AppColors.chartSeries[1],
                  radius: 18,
                  showTitle: false,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LegendItem(
                color: AppColors.chartSeries[0],
                label: 'Input Tokens',
                value:
                    '${TokenDateUtils.formatCompactTokens(inputTokens)} (${((inputTokens / total) * 100).round()}%)',
              ),
              const SizedBox(height: AppSpacing.xs),
              _LegendItem(
                color: AppColors.chartSeries[1],
                label: 'Output Tokens',
                value:
                    '${TokenDateUtils.formatCompactTokens(outputTokens)} (${((outputTokens / total) * 100).round()}%)',
              ),
              if (cachedTokens > 0) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Cached input: ${TokenDateUtils.formatCompactTokens(cachedTokens)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
        Text(value, style: theme.textTheme.labelMedium),
      ],
    );
  }
}

class _ModelBreakdownRow extends StatelessWidget {
  final String model;
  final int tokens;
  final int totalTokens;

  const _ModelBreakdownRow({
    required this.model,
    required this.tokens,
    required this.totalTokens,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = totalTokens > 0 ? (tokens / totalTokens).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                model,
                style: theme.textTheme.labelLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${TokenDateUtils.formatCompactTokens(tokens)} (${(pct * 100).round()}%)',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}
