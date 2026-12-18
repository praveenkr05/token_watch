import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/presentation/providers/api_keys_provider.dart';
import 'package:token_watch/presentation/providers/engine_provider.dart';
import 'package:token_watch/presentation/providers/settings_provider.dart';
import 'package:token_watch/presentation/providers/usage_provider.dart';
import 'package:token_watch/presentation/widgets/common/connection_status_badge.dart';
import 'package:token_watch/presentation/widgets/common/empty_state.dart';
import 'package:token_watch/presentation/widgets/common/error_widget.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/section_header.dart';
import 'package:token_watch/presentation/widgets/common/telemetry_ring.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';
import 'package:token_watch/presentation/widgets/common/usage_progress_indicator.dart';

class ProviderDetailScreen extends ConsumerWidget {
  final String providerIdString;

  const ProviderDetailScreen({super.key, required this.providerIdString});

  ProviderId get _providerId => ProviderId.values.firstWhere(
        (e) => e.id == providerIdString,
        orElse: () => ProviderId.openai,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final usageState = ref.watch(usageStateProvider);
    final settings = ref.watch(settingsNotifierProvider);
    final apiKeysState = ref.watch(apiKeysNotifierProvider);
    final descriptor =
        ref.watch(providerRegistryProvider).getDescriptor(_providerId);

    final snapshot = usageState.snapshots[_providerId];
    final error = usageState.errors[_providerId];
    final isRefreshing = usageState.isRefreshing[_providerId] ?? false;
    final isConfigured = apiKeysState.isConfigured(_providerId);
    final maskedKey = apiKeysState.maskedKeyFor(_providerId);
    final monthlyBudget = settings.monthlyBudgetFor(_providerId);

    final freshness =
        snapshot?.effectiveFreshness(settings.ttl) ?? DataFreshness.unavailable;

    return Scaffold(
      appBar: AppBar(
        title: Text(_providerId.displayName),
        actions: [
          if (isConfigured)
            IconButton(
              tooltip: 'Refresh ${_providerId.displayName}',
              onPressed: isRefreshing
                  ? null
                  : () => ref
                      .read(usageNotifierProvider.notifier)
                      .refreshProvider(_providerId),
              icon: isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: isConfigured
            ? () => ref
                .read(usageNotifierProvider.notifier)
                .refreshProvider(_providerId)
            : () async {},
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            // Identity Header
            TokenGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProviderIcon(providerId: _providerId, radius: 22),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _providerId.displayName,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (!isConfigured)
                                  ConnectionStatusBadge.notConnected()
                                else if (error != null)
                                  ConnectionStatusBadge.error()
                                else
                                  ConnectionStatusBadge.fromFreshness(
                                    freshness,
                                  ),
                                if (snapshot?.fetchedAt != null)
                                  Text(
                                    'Updated ${TokenDateUtils.formatRelative(snapshot!.fetchedAt)}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (snapshot?.statusMessage != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSm,
                        ),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Text(
                        snapshot!.statusMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Dark Forest-Emerald Spend vs Budget Hero Card
            if (isConfigured && snapshot != null) ...[
              const SizedBox(height: AppSpacing.md),
              _ProviderSpendHeroCard(
                snapshot: snapshot,
                monthlyBudget: monthlyBudget,
                error: error,
              ),
            ],

            if (error != null) ...[
              TokenErrorWidget(
                title: 'Synchronization Error',
                message: error,
                onRetry: () => ref
                    .read(usageNotifierProvider.notifier)
                    .refreshProvider(_providerId),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (!isConfigured) ...[
              TokenEmptyState(
                icon: Icons.key_outlined,
                title: '${_providerId.displayName} is not connected',
                subtitle:
                    'Add your credentials to verify connection and fetch supported metrics.',
                action: FilledButton.icon(
                  onPressed: () =>
                      context.push('/providers/connect/${_providerId.id}'),
                  icon: const Icon(Icons.add_link_rounded),
                  label: const Text('Connect Provider'),
                ),
              ),
            ] else if (snapshot != null && snapshot.hasData) ...[
              // Usage Periods
              const SectionHeader(title: 'Usage'),
              const SizedBox(height: AppSpacing.xs),
              _PeriodUsageCard(
                label: 'Today / Session',
                used: snapshot.sessionUsed,
                limit: snapshot.sessionLimit,
                percent: snapshot.sessionPercent,
                color: snapshot.sessionLevel.color,
              ),
              const SizedBox(height: AppSpacing.xs),
              _PeriodUsageCard(
                label: 'Last 7 Days',
                used: snapshot.weeklyUsed,
                limit: snapshot.weeklyLimit,
                percent: snapshot.weeklyPercent,
                color: snapshot.weeklyLevel.color,
              ),
              const SizedBox(height: AppSpacing.xs),
              _PeriodUsageCard(
                label: 'Current Month',
                used: snapshot.monthlyUsed,
                limit: snapshot.monthlyLimit,
                percent: snapshot.monthlyPercent,
                color: snapshot.monthlyLevel.color,
                resetAt: snapshot.lastReset,
              ),

              // Token & Request Breakdown
              if (snapshot.inputTokens != null ||
                  snapshot.outputTokens != null ||
                  snapshot.requestCount != null) ...[
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Token & Request Breakdown'),
                const SizedBox(height: AppSpacing.xs),
                TokenGlassCard(
                  child: Column(
                    children: [
                      _MetricRow(
                        label: 'Input Tokens',
                        value: TokenDateUtils.formatCompactTokens(
                          snapshot.inputTokens,
                        ),
                      ),
                      const Divider(height: 16),
                      _MetricRow(
                        label: 'Output Tokens',
                        value: TokenDateUtils.formatCompactTokens(
                          snapshot.outputTokens,
                        ),
                      ),
                      if (snapshot.cachedTokens != null &&
                          snapshot.cachedTokens! > 0) ...[
                        const Divider(height: 16),
                        _MetricRow(
                          label: 'Cached Input Tokens',
                          value: TokenDateUtils.formatCompactTokens(
                            snapshot.cachedTokens,
                          ),
                        ),
                      ],
                      if (snapshot.requestCount != null) ...[
                        const Divider(height: 16),
                        _MetricRow(
                          label: 'API Requests',
                          value: '${snapshot.requestCount}',
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // Cost Section
              if (snapshot.estimatedCost != null) ...[
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Cost'),
                const SizedBox(height: AppSpacing.xs),
                TokenGlassCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              TokenDateUtils.formatCost(
                                snapshot.estimatedCost,
                                currency: snapshot.currency,
                              ),
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              snapshot.costIsEstimated
                                  ? 'Estimated from token counts & model pricing'
                                  : 'Authoritative billing reported by provider',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ConnectionStatusBadge(
                        label: snapshot.costIsEstimated
                            ? 'Estimated'
                            : 'Authoritative',
                        tooltip: snapshot.costIsEstimated
                            ? 'Estimated from token counts & model pricing'
                            : 'Authoritative billing reported by provider',
                        color: snapshot.costIsEstimated
                            ? AppColors.warning
                            : AppColors.success,
                      ),
                    ],
                  ),
                ),
              ],

              // Model Breakdown
              if (snapshot.modelBreakdown.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: 'Models'),
                const SizedBox(height: AppSpacing.xs),
                TokenGlassCard(
                  child: Column(
                    children: [
                      for (int i = 0;
                          i < snapshot.modelBreakdown.entries.length;
                          i++) ...[
                        _ModelRow(
                          usage: snapshot.modelBreakdown.entries
                              .elementAt(i)
                              .value,
                        ),
                        if (i < snapshot.modelBreakdown.length - 1)
                          const Divider(height: 16),
                      ],
                    ],
                  ),
                ),
              ],
            ],

            // Connection, Budget & Limitations Section
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              title: (descriptor?.capabilities.isFixedPlan ?? false)
                  ? 'Plan Quota Alert'
                  : 'Monthly Spend Budget',
            ),
            const SizedBox(height: AppSpacing.xs),
            Builder(
              builder: (context) {
                final isFixedPlan =
                    descriptor?.capabilities.isFixedPlan ?? false;
                final activeCurrency =
                    snapshot?.currency ?? settings.preferredCurrency;
                final budgetVal = settings.monthlyBudgetFor(_providerId);
                final quotaPct = settings.quotaThresholdPercentFor(_providerId);
                return TokenGlassCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isFixedPlan
                                  ? 'Alert at ${(quotaPct ?? settings.alertThreshold * 100).round()}% of plan quota'
                                  : (budgetVal != null
                                      ? '${TokenDateUtils.formatCost(budgetVal, currency: activeCurrency)} / month'
                                      : 'No monthly budget set'),
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isFixedPlan
                                  ? 'Fixed-plan usage alerts trigger by quota %.'
                                  : 'Alerts at ${(settings.alertThreshold * 100).round()}% of cap ($activeCurrency).',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showBudgetDialog(
                          context,
                          ref,
                          isFixedPlan ? quotaPct : budgetVal,
                          isFixedPlan: isFixedPlan,
                          currency: activeCurrency,
                        ),
                        child: Text(
                          (isFixedPlan ? quotaPct != null : budgetVal != null)
                              ? 'Edit'
                              : (isFixedPlan ? 'Set %' : 'Set Budget'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Connection & Capabilities'),
            const SizedBox(height: AppSpacing.xs),
            TokenGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MetricRow(
                    label: 'Credential',
                    value: maskedKey ?? 'Not configured',
                  ),
                  const Divider(height: 16),
                  _MetricRow(
                    label: 'Source',
                    value: snapshot?.sourceUsed?.toUpperCase() ?? 'API',
                  ),
                  if (descriptor != null) ...[
                    const Divider(height: 16),
                    Text(
                      'Provider Limitations',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      descriptor.capabilities.limitationNote,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/providers/connect/${_providerId.id}'),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit Credentials'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    double? currentValue, {
    required bool isFixedPlan,
    required String currency,
  }) async {
    final controller = TextEditingController(
      text: currentValue != null ? currentValue.toStringAsFixed(0) : '',
    );
    final symbol = TokenDateUtils.currencySymbol(currency);
    final result = await showDialog<double?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isFixedPlan
              ? '${_providerId.displayName} Quota Alert (%)'
              : '${_providerId.displayName} Monthly Budget',
        ),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                isFixedPlan ? 'Alert threshold (%)' : 'Monthly cap ($currency)',
            hintText: isFixedPlan ? 'e.g. 85' : 'e.g. 50',
            prefixText: isFixedPlan ? null : '$symbol ',
            suffixText: isFixedPlan ? '%' : null,
          ),
        ),
        actions: [
          if (currentValue != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 0.0),
              child: const Text('Clear'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!context.mounted) return;
    if (result != null) {
      final notifier = ref.read(settingsNotifierProvider.notifier);
      if (isFixedPlan) {
        await notifier.setQuotaThresholdPercent(
          _providerId,
          result <= 0 ? null : result,
        );
      } else {
        await notifier.setMonthlyBudget(
          _providerId,
          result <= 0 ? null : result,
        );
      }
    }
  }
}

class _PeriodUsageCard extends StatelessWidget {
  final String label;
  final int? used;
  final int? limit;
  final double percent;
  final Color color;
  final DateTime? resetAt;

  const _PeriodUsageCard({
    required this.label,
    required this.used,
    required this.limit,
    required this.percent,
    required this.color,
    this.resetAt,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final hasValidLimit = limit != null && limit! > 0;

    return TokenGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  used != null
                      ? (hasValidLimit
                          ? '${TokenDateUtils.formatCompactTokens(used)} / ${TokenDateUtils.formatCompactTokens(limit)}'
                          : TokenDateUtils.formatCompactTokens(used))
                      : 'Not available',
                  style: theme.textTheme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (hasValidLimit && used != null) ...[
            const SizedBox(height: AppSpacing.xs),
            UsageProgressIndicator(percent: percent, color: color),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(percent * 100).toStringAsFixed(0)}% used',
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
                if (resetAt != null)
                  Text(
                    TokenDateUtils.formatResetCountdown(resetAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetricRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            style: theme.textTheme.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ModelRow extends StatelessWidget {
  final ModelUsage usage;
  const _ModelRow({required this.usage});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(usage.model, style: theme.textTheme.labelLarge),
              const SizedBox(height: 2),
              Text(
                'In: ${TokenDateUtils.formatCompactTokens(usage.inputTokens)}  •  Out: ${TokenDateUtils.formatCompactTokens(usage.outputTokens)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Text(
          TokenDateUtils.formatCompactTokens(usage.totalTokens),
          style: theme.textTheme.titleSmall,
        ),
      ],
    );
  }
}

class _ProviderSpendHeroCard extends StatelessWidget {
  final ProviderSnapshot snapshot;
  final double? monthlyBudget;
  final String? error;

  const _ProviderSpendHeroCard({
    required this.snapshot,
    required this.monthlyBudget,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spend = snapshot.estimatedCost;
    final hasBudget = monthlyBudget != null && monthlyBudget! > 0;
    final budgetPct = (hasBudget && spend != null)
        ? (spend / monthlyBudget!).clamp(0.0, 1.0)
        : 0.0;
    final hasQuota = snapshot.hasValidMonthlyLimit ||
        snapshot.hasValidWeeklyLimit ||
        snapshot.hasValidSessionLimit;
    final quotaPct = snapshot.hasValidMonthlyLimit
        ? snapshot.monthlyPercent
        : (snapshot.hasValidWeeklyLimit
            ? snapshot.weeklyPercent
            : (snapshot.hasValidSessionLimit ? snapshot.sessionPercent : 0.0));
    final ringPct = hasBudget ? budgetPct : (hasQuota ? quotaPct : 1.0);
    final ringColor = error != null
        ? AppColors.error
        : (ringPct >= 0.9
            ? AppColors.error
            : (ringPct >= 0.75 ? AppColors.warning : AppColors.accentDark));
    final ringCenter = hasBudget
        ? '${(budgetPct * 100).round()}%'
        : (hasQuota ? '${(quotaPct * 100).round()}%' : 'Live');
    final ringSub = hasBudget ? 'budget' : (hasQuota ? 'quota' : 'active');

    final tokens = snapshot.monthlyUsed ??
        snapshot.weeklyUsed ??
        snapshot.sessionUsed ??
        ((snapshot.inputTokens ?? 0) + (snapshot.outputTokens ?? 0));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.forestCard, AppColors.forestCardEnd],
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(
          color: AppColors.accentDark.withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestCard.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spend != null ? 'Cycle Spend' : 'Cycle Usage',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      spend != null
                          ? TokenDateUtils.formatCost(
                              spend,
                              currency: snapshot.currency,
                            )
                          : TokenDateUtils.formatCompactTokens(tokens),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    if (hasBudget && spend != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        '/ ${TokenDateUtils.formatCost(monthlyBudget, currency: snapshot.currency)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  spend != null
                      ? '${TokenDateUtils.formatCompactTokens(tokens)} tokens recorded'
                      : 'tokens this reporting cycle',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          TelemetryRing(
            percent: ringPct,
            color: ringColor,
            centerLabel: ringCenter,
            subLabel: ringSub,
            textColor: Colors.white,
            trackColor: Colors.white.withValues(alpha: 0.16),
          ),
        ],
      ),
    );
  }
}
