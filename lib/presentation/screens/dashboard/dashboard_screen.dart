import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/presentation/providers/analytics_provider.dart';
import 'package:token_watch/presentation/providers/api_keys_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/cards/provider_card.dart';
import 'package:token_watch/presentation/widgets/charts/trend_line_chart.dart';
import 'package:token_watch/presentation/widgets/common/empty_state.dart';
import 'package:token_watch/presentation/widgets/common/loading_widget.dart';
import 'package:token_watch/presentation/widgets/common/section_header.dart';
import 'package:token_watch/presentation/widgets/common/telemetry_ring.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';
import 'package:token_watch/presentation/widgets/common/usage_progress_indicator.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final usageState = ref.watch(usageStateProvider);
    final settings = ref.watch(settingsNotifierProvider);
    final apiKeysState = ref.watch(apiKeysNotifierProvider);
    final analyticsState = ref.watch(analyticsNotifierProvider);

    final connectedIds =
        ProviderId.values.where((id) => apiKeysState.isConfigured(id)).toList();
    final enabledConnected =
        connectedIds.where((id) => settings.isProviderEnabled(id)).toList();

    final healthyCount =
        enabledConnected.where((id) => usageState.errors[id] == null).length;
    final attentionCount =
        enabledConnected.where((id) => usageState.errors[id] != null).length;

    double totalSpendUsd = 0.0;
    double totalBudgetUsd = 0.0;
    bool hasAnyAuthoritativeSpend = false;
    bool hasAnyEstimatedSpend = false;
    int totalMonthTokens = 0;

    for (final id in enabledConnected) {
      final snap = usageState.snapshots[id];
      final b = settings.monthlyBudgetFor(id);
      if (b != null) totalBudgetUsd += b;
      if (snap != null) {
        if (snap.estimatedCost != null && snap.estimatedCost! > 0) {
          totalSpendUsd += snap.estimatedCost!;
          if (snap.costIsEstimated) {
            hasAnyEstimatedSpend = true;
          } else {
            hasAnyAuthoritativeSpend = true;
          }
        }
        totalMonthTokens += snap.monthlyUsed ??
            snap.weeklyUsed ??
            snap.sessionUsed ??
            ((snap.inputTokens ?? 0) + (snap.outputTokens ?? 0));
      }
    }

    final isInitialLoading = usageState.refreshState == RefreshState.loading &&
        !usageState.hasData &&
        connectedIds.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cs.primary, cs.secondary],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.token_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Token Watch',
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    DateFormat('EEE, MMM d').format(DateTime.now()),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (usageState.activeAlerts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _FrostedCircleAction(
                tooltip: '${usageState.activeAlerts.length} active alerts',
                onPressed: () => _showAlertsSheet(context, ref, usageState),
                child: Badge(
                  label: Text('${usageState.activeAlerts.length}'),
                  child: const Icon(Icons.notifications_outlined, size: 19),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: _FrostedCircleAction(
              tooltip: 'Refresh all providers',
              onPressed: usageState.refreshState == RefreshState.loading
                  ? null
                  : () => ref.read(usageNotifierProvider.notifier).refreshAll(),
              child: usageState.refreshState == RefreshState.loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 19),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(usageNotifierProvider.notifier).refreshAll(),
        child: isInitialLoading
            ? const TokenLoadingWidget(isFullPage: true)
            : enabledConnected.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: AppSpacing.xl),
                      TokenEmptyState(
                        icon: Icons.hub_outlined,
                        title: connectedIds.isEmpty
                            ? 'Connect your first AI provider'
                            : 'All connected providers are disabled',
                        subtitle: connectedIds.isEmpty
                            ? 'Add an API key for OpenAI, Anthropic, Google, Copilot, OpenRouter, or DeepSeek.'
                            : 'Enable one or more providers in Settings to view live usage and telemetry.',
                        action: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton(
                              onPressed: () => context.go(
                                connectedIds.isEmpty
                                    ? '/providers'
                                    : '/settings',
                              ),
                              child: Text(
                                connectedIds.isEmpty
                                    ? 'Connect Provider'
                                    : 'Manage in Settings',
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => context.push('/onboarding'),
                              child: const Text('How it works'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      if (usageState.activeAlerts.isNotEmpty) ...[
                        for (int i = 0;
                            i < usageState.activeAlerts.length;
                            i++) ...[
                          _AlertBanner(
                            title: usageState.activeAlerts[i].title,
                            message: usageState.activeAlerts[i].message,
                            isCritical:
                                usageState.activeAlerts[i].severity.name ==
                                    'critical',
                            onDismiss: () => ref
                                .read(usageNotifierProvider.notifier)
                                .dismissAlert(i),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                      ],

                      // Hero Spend Telemetry Card with Radial Ring
                      _SpendHeroCard(
                        totalSpendUsd: totalSpendUsd,
                        totalBudgetUsd: totalBudgetUsd,
                        totalTokens: totalMonthTokens,
                        healthyCount: healthyCount,
                        connectedCount: enabledConnected.length,
                        hasAuthoritative: hasAnyAuthoritativeSpend,
                        hasEstimated: hasAnyEstimatedSpend,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Providers Section
                      SectionHeader(
                        title: 'Providers',
                        subtitle: attentionCount > 0
                            ? '$attentionCount need attention'
                            : null,
                        trailing: TextButton(
                          onPressed: () => context.go('/providers'),
                          child: const Text('Manage'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final id in enabledConnected) ...[
                        ProviderCard(
                          providerId: id,
                          snapshot: usageState.snapshots[id],
                          error: usageState.errors[id],
                          isConfigured: true,
                          isRefreshing: usageState.isRefreshing[id] ?? false,
                          ttl: settings.ttl,
                          monthlyBudgetUsd: settings.monthlyBudgetFor(id),
                          onTap: () => context.push('/provider/${id.id}'),
                          onRefresh: () => ref
                              .read(usageNotifierProvider.notifier)
                              .refreshProvider(id),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],

                      // Usage Activity Chart
                      const SizedBox(height: AppSpacing.sm),
                      SectionHeader(
                        title: 'Usage Trend',
                        trailing: TextButton(
                          onPressed: () => context.go('/analytics'),
                          child: const Text('Analytics'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TokenGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Daily Tokens',
                                  style: theme.textTheme.titleSmall,
                                ),
                                SegmentedButton<AnalyticsPeriod>(
                                  showSelectedIcon: false,
                                  style: const ButtonStyle(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  segments: const [
                                    ButtonSegment(
                                      value: AnalyticsPeriod.sevenDays,
                                      label: Text('7D'),
                                    ),
                                    ButtonSegment(
                                      value: AnalyticsPeriod.thirtyDays,
                                      label: Text('30D'),
                                    ),
                                  ],
                                  selected: {
                                    analyticsState.selectedPeriod ==
                                            AnalyticsPeriod.thirtyDays
                                        ? AnalyticsPeriod.thirtyDays
                                        : AnalyticsPeriod.sevenDays,
                                  },
                                  onSelectionChanged: (sel) {
                                    ref
                                        .read(
                                            analyticsNotifierProvider.notifier)
                                        .setPeriod(sel.first);
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TrendLineChart(
                              points: analyticsState.summary.dailySeries,
                              height: 165,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Recent Activity Feed
                      const SectionHeader(title: 'Recent Activity'),
                      const SizedBox(height: AppSpacing.xs),
                      Builder(
                        builder: (context) {
                          final visibleEvents = usageState.activityEvents
                              .where(
                                (e) => settings.isProviderEnabled(e.providerId),
                              )
                              .toList();
                          if (visibleEvents.isEmpty) {
                            return TokenGlassCard(
                              child: Text(
                                'No activity events yet.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            );
                          }
                          return TokenGlassCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            child: Column(
                              children: [
                                for (int i = 0;
                                    i < visibleEvents.length && i < 5;
                                    i++) ...[
                                  _ActivityRow(event: visibleEvents[i]),
                                  if (i < visibleEvents.length - 1 && i < 4)
                                    const Divider(height: 1),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
      ),
    );
  }

  void _showAlertsSheet(
    BuildContext context,
    WidgetRef ref,
    UsageState usageState,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Active Alerts', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < usageState.activeAlerts.length; i++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: usageState.activeAlerts[i].severity.name ==
                                      'critical'
                                  ? AppColors.error
                                  : AppColors.warning,
                            ),
                          ),
                          title: Text(usageState.activeAlerts[i].title),
                          subtitle: Text(usageState.activeAlerts[i].message),
                          trailing: IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              ref
                                  .read(usageNotifierProvider.notifier)
                                  .dismissAlert(i);
                              Navigator.pop(ctx);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpendHeroCard extends StatelessWidget {
  final double totalSpendUsd;
  final double totalBudgetUsd;
  final int totalTokens;
  final int healthyCount;
  final int connectedCount;
  final bool hasAuthoritative;
  final bool hasEstimated;

  const _SpendHeroCard({
    required this.totalSpendUsd,
    required this.totalBudgetUsd,
    required this.totalTokens,
    required this.healthyCount,
    required this.connectedCount,
    required this.hasAuthoritative,
    required this.hasEstimated,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBudget = totalBudgetUsd > 0;
    final budgetPct =
        hasBudget ? (totalSpendUsd / totalBudgetUsd).clamp(0.0, 1.0) : 0.0;
    final healthPct = connectedCount > 0
        ? (healthyCount / connectedCount).clamp(0.0, 1.0)
        : 0.0;
    final ringPct = hasBudget ? budgetPct : healthPct;
    final ringColor = hasBudget
        ? (budgetPct >= 0.9
            ? AppColors.error
            : (budgetPct >= 0.75 ? AppColors.warning : AppColors.accentDark))
        : (healthyCount == connectedCount
            ? AppColors.accentDark
            : AppColors.warning);
    final ringCenter = hasBudget
        ? '${(budgetPct * 100).round()}%'
        : '$healthyCount/$connectedCount';
    final ringSub = hasBudget ? 'budget' : 'healthy';

    final qual = hasAuthoritative && hasEstimated
        ? 'Mixed billed + est.'
        : hasAuthoritative
            ? 'Billed spend'
            : hasEstimated
                ? 'Estimated'
                : 'This month';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.forestCard,
            AppColors.forestCardEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(
          color: AppColors.accentDark.withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestCard.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Monthly Spend',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        qual,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.accentDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      TokenDateUtils.formatCost(totalSpendUsd),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    if (hasBudget) ...[
                      const SizedBox(width: 6),
                      Text(
                        '/ \$${totalBudgetUsd.toStringAsFixed(0)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${TokenDateUtils.formatCompactTokens(totalTokens)} tokens this cycle',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                if (hasBudget) ...[
                  const SizedBox(height: AppSpacing.sm),
                  UsageProgressIndicator(
                    percent: budgetPct,
                    color: ringColor,
                    height: 5,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TelemetryRing(
            percent: ringPct,
            color: ringColor,
            centerLabel: ringCenter,
            subLabel: ringSub,
            size: 68,
            textColor: Colors.white,
            trackColor: Colors.white.withValues(alpha: 0.16),
          ),
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  final String title;
  final String message;
  final bool isCritical;
  final VoidCallback onDismiss;

  const _AlertBanner({
    required this.title,
    required this.message,
    required this.isCritical,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final color = isCritical ? AppColors.error : AppColors.warning;
    final theme = Theme.of(context);
    return TokenGlassCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      borderColor: color.withValues(alpha: 0.4),
      backgroundColor: color.withValues(alpha: 0.08),
      child: Row(
        children: [
          Icon(
            isCritical
                ? Icons.error_outline_rounded
                : Icons.warning_amber_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: theme.textTheme.labelLarge?.copyWith(color: color)),
                Text(
                  message,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 16),
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final ActivityEvent event;
  const _ActivityRow({required this.event});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final color = switch (event.type) {
      ActivityEventType.refreshSuccess => AppColors.success,
      ActivityEventType.thresholdWarning => AppColors.warning,
      ActivityEventType.limitReached ||
      ActivityEventType.authFailure ||
      ActivityEventType.connectionFailure =>
        AppColors.error,
      ActivityEventType.credentialUpdated ||
      ActivityEventType.providerToggled =>
        AppColors.info,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${event.providerId.displayName} • ${event.type.label}',
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  event.message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            TokenDateUtils.formatRelative(event.timestamp),
            style: theme.textTheme.labelSmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _FrostedCircleAction extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;

  const _FrostedCircleAction({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: isDark
                ? cs.surfaceContainer.withValues(alpha: 0.72)
                : Colors.white.withValues(alpha: 0.85),
            shape: CircleBorder(
              side: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : cs.outline.withValues(alpha: 0.8),
              ),
            ),
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
