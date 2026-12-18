import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';
import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/entities/usage_level.dart';
import 'package:token_watch/presentation/widgets/common/connection_status_badge.dart';
import 'package:token_watch/presentation/widgets/common/provider_icon.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';
import 'package:token_watch/presentation/widgets/common/usage_progress_indicator.dart';

/// Compact, scannable provider telemetry card without wordy paragraphs.
class ProviderCard extends StatelessWidget {
  final ProviderId providerId;
  final ProviderSnapshot? snapshot;
  final String? error;
  final bool isConfigured;
  final bool isRefreshing;
  final Duration ttl;
  final double? monthlyBudgetUsd;
  final VoidCallback onTap;
  final VoidCallback? onRefresh;

  const ProviderCard({
    super.key,
    required this.providerId,
    required this.snapshot,
    this.error,
    required this.isConfigured,
    this.isRefreshing = false,
    this.ttl = const Duration(minutes: 5),
    this.monthlyBudgetUsd,
    required this.onTap,
    this.onRefresh,
  });

  String _conciseStatusNote(ProviderSnapshot? snap) {
    final msg = snap?.statusMessage;
    if (msg == null || msg.isEmpty) return '';
    final lower = msg.toLowerCase();
    if (lower.contains('admin')) return 'Admin key required for usage';
    if (lower.contains('google ai studio') || lower.contains('cloud console')) {
      return 'Key verified • No usage API';
    }
    if (lower.contains('organization slug')) {
      return 'Pat verified • Add org for Copilot metrics';
    }
    return msg;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final snap = snapshot;

    final freshness =
        snap?.effectiveFreshness(ttl) ?? DataFreshness.unavailable;
    final badge = !isConfigured
        ? ConnectionStatusBadge.notConnected(compact: true)
        : error != null
            ? ConnectionStatusBadge.error(compact: true)
            : ConnectionStatusBadge.fromFreshness(freshness, compact: true);

    final hasUsage = snap != null &&
        (snap.monthlyUsed != null ||
            snap.weeklyUsed != null ||
            snap.sessionUsed != null);

    final primaryUsed =
        snap?.monthlyUsed ?? snap?.weeklyUsed ?? snap?.sessionUsed;
    final primaryLimit = snap != null && snap.hasValidMonthlyLimit
        ? snap.monthlyLimit
        : snap != null && snap.hasValidWeeklyLimit
            ? snap.weeklyLimit
            : snap != null && snap.hasValidSessionLimit
                ? snap.sessionLimit
                : null;
    final primaryPercent = snap != null && snap.hasValidMonthlyLimit
        ? snap.monthlyPercent
        : snap != null && snap.hasValidWeeklyLimit
            ? snap.weeklyPercent
            : snap != null && snap.hasValidSessionLimit
                ? snap.sessionPercent
                : null;
    final primaryLevel = snap != null && snap.hasValidMonthlyLimit
        ? snap.monthlyLevel
        : snap != null && snap.hasValidWeeklyLimit
            ? snap.weeklyLevel
            : snap?.sessionLevel;

    final hasBudget = monthlyBudgetUsd != null &&
        monthlyBudgetUsd! > 0 &&
        snap?.estimatedCost != null;
    final budgetPercent = hasBudget
        ? (snap!.estimatedCost! / monthlyBudgetUsd!).clamp(0.0, 1.0)
        : null;
    final budgetLevel = budgetPercent != null
        ? UsageLevel.fromPercent(budgetPercent * 100)
        : null;

    final conciseNote = _conciseStatusNote(snap);

    return TokenGlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm + 2,
        AppSpacing.sm + 2,
        AppSpacing.md,
        AppSpacing.sm + 2,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 3,
              decoration: BoxDecoration(
                color: error != null ? cs.error : providerId.brandColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ProviderIcon(providerId: providerId, radius: 16),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              providerId.displayName,
                              style: theme.textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              snap?.fetchedAt != null
                                  ? TokenDateUtils.formatRelative(
                                      snap!.fetchedAt)
                                  : isConfigured
                                      ? 'Pending sync'
                                      : 'Tap to connect',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      badge,
                      if (onRefresh != null && isConfigured) ...[
                        const SizedBox(width: 2),
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: IconButton(
                            tooltip: 'Refresh ${providerId.displayName}',
                            padding: EdgeInsets.zero,
                            onPressed: isRefreshing ? null : onRefresh,
                            icon: isRefreshing
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Icon(
                                    Icons.refresh_rounded,
                                    size: 17,
                                    color: cs.onSurfaceVariant,
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      error!,
                      style:
                          theme.textTheme.bodySmall?.copyWith(color: cs.error),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ] else if (hasUsage) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          TokenDateUtils.formatCompactTokens(primaryUsed),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            primaryLimit != null
                                ? '/ ${TokenDateUtils.formatCompactTokens(primaryLimit)}'
                                    '${providerId == ProviderId.copilot ? ' seats' : (providerId == ProviderId.openrouter && snap.monthlyLimit == null ? ' reqs' : '')}'
                                : 'tokens',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (snap.estimatedCost != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${TokenDateUtils.formatCost(snap.estimatedCost, currency: snap.currency)}'
                              '${snap.costIsEstimated ? ' est.' : ''}',
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ),
                    if (primaryPercent != null && primaryLevel != null) ...[
                      const SizedBox(height: 6),
                      UsageProgressIndicator(
                        percent: primaryPercent,
                        color: primaryLevel.color,
                        height: 5,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${(primaryPercent * 100).toStringAsFixed(0)}% used',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: primaryLevel.color,
                            ),
                          ),
                          if (snap.lastReset != null)
                            Text(
                              TokenDateUtils.formatResetCountdown(
                                  snap.lastReset),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ] else if (budgetPercent != null &&
                        budgetLevel != null) ...[
                      const SizedBox(height: 6),
                      UsageProgressIndicator(
                        percent: budgetPercent,
                        color: budgetLevel.color,
                        height: 5,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(budgetPercent * 100).toStringAsFixed(0)}% of ${TokenDateUtils.formatCost(monthlyBudgetUsd, currency: snap.currency)} budget',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: budgetLevel.color,
                        ),
                      ),
                    ],
                  ] else if (snap?.estimatedCost != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            TokenDateUtils.formatCost(snap!.estimatedCost,
                                currency: snap.currency),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          snap.costIsEstimated ? 'est. spend' : 'this month',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    if (budgetPercent != null && budgetLevel != null) ...[
                      const SizedBox(height: 6),
                      UsageProgressIndicator(
                        percent: budgetPercent,
                        color: budgetLevel.color,
                        height: 5,
                      ),
                    ],
                  ] else if (conciseNote.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      conciseNote,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
