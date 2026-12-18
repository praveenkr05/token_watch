import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_colors.dart';
import 'package:token_watch/core/constants/app_spacing.dart';
import 'package:token_watch/core/utils/date_utils.dart';
import 'package:token_watch/domain/services/analytics_service.dart';
import 'package:token_watch/presentation/widgets/common/token_glass_card.dart';

/// Displays daily usage velocity, peak day, and 30-day pace from real history.
class TokenSpendVelocityCard extends StatelessWidget {
  final AnalyticsSummary summary;
  final String currency;

  const TokenSpendVelocityCard({
    super.key,
    required this.summary,
    this.currency = 'USD',
  });

  @override
  Widget build(BuildContext context) {
    final days = summary.dailySeries.length;
    if (days == 0) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final avgTokens = (summary.totalTokens / days).round();
    final avgCost = summary.totalCost / days;
    final projectedMonthly = days >= 2 && summary.totalCost > 0
        ? TokenDateUtils.formatCost(avgCost * 30, currency: currency)
        : null;

    return TokenGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.speed_rounded, size: 17, color: cs.primary),
              const SizedBox(width: 8),
              Text('Usage Velocity', style: theme.textTheme.titleSmall),
              const Spacer(),
              Text(
                '$days active ${days == 1 ? 'day' : 'days'}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _VelocityStat(
                  label: 'Daily Avg',
                  value: TokenDateUtils.formatCompactTokens(avgTokens),
                  sublabel: summary.totalCost > 0
                      ? '${TokenDateUtils.formatCost(avgCost, currency: currency)} / day'
                      : 'tokens / day',
                ),
              ),
              if (summary.peakDate != null)
                Expanded(
                  child: _VelocityStat(
                    label: 'Peak Day',
                    value: TokenDateUtils.formatCompactTokens(
                      summary.peakTokens,
                    ),
                    sublabel: TokenDateUtils.formatShortDate(summary.peakDate!),
                  ),
                ),
              if (projectedMonthly != null)
                Expanded(
                  child: _VelocityStat(
                    label: '30d Pace (est.)',
                    value: projectedMonthly,
                    sublabel: '$days-day avg',
                    accent: AppColors.secondaryDark,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VelocityStat extends StatelessWidget {
  final String label;
  final String value;
  final String sublabel;
  final Color? accent;

  const _VelocityStat({
    required this.label,
    required this.value,
    required this.sublabel,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            color: accent ?? cs.onSurface,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          sublabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
