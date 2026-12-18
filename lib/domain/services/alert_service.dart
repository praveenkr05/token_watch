import '../entities/activity_event.dart';
import '../entities/provider_id.dart';
import '../entities/provider_snapshot.dart';
import '../entities/settings_config.dart';

enum AlertSeverity { warning, critical }

class UsageAlert {
  final ProviderId providerId;
  final ActivityEventType type;
  final AlertSeverity severity;
  final String title;
  final String message;
  final double? usagePercent;
  final DateTime triggeredAt;

  const UsageAlert({
    required this.providerId,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    this.usagePercent,
    required this.triggeredAt,
  });
}

class AlertService {
  final Duration cooldown;
  final Map<String, DateTime> _lastTriggered = {};

  AlertService({this.cooldown = const Duration(minutes: 15)});

  /// Legacy helper: returns providers whose valid limit usage >= threshold.
  List<ProviderId> checkThresholds(
    Map<ProviderId, ProviderSnapshot> snapshots,
    double threshold,
  ) {
    final exceeded = <ProviderId>[];
    for (final e in snapshots.entries) {
      final s = e.value;
      final pct = _highestValidPercent(s);
      if (pct != null && pct >= threshold) {
        exceeded.add(e.key);
      }
    }
    return exceeded;
  }

  /// Evaluates snapshots and errors against settings, respecting cooldowns
  /// and only firing quota alerts when valid limits exist.
  List<UsageAlert> evaluate({
    required Map<ProviderId, ProviderSnapshot> snapshots,
    required Map<ProviderId, String> errors,
    required SettingsConfig settings,
  }) {
    if (!settings.notificationsEnabled) return const [];

    final now = DateTime.now();
    final alerts = <UsageAlert>[];

    for (final entry in snapshots.entries) {
      final id = entry.key;
      if (!settings.isProviderEnabled(id) || !settings.isAlertEnabledFor(id)) {
        continue;
      }
      final snap = entry.value;
      final pct = _highestValidPercent(snap);
      final budget = settings.monthlyBudgetFor(id);
      final budgetPct = (budget != null && snap.estimatedCost != null)
          ? (snap.estimatedCost! / budget)
          : null;
      final effectivePct = _maxPercent(pct, budgetPct);
      final providerQuotaPct = settings.quotaThresholdPercentFor(id);
      final threshold = providerQuotaPct != null
          ? (providerQuotaPct / 100.0).clamp(0.05, 1.0)
          : settings.alertThreshold;

      if (effectivePct != null) {
        final isBudget = budgetPct != null && (pct == null || budgetPct >= pct);
        final subject = isBudget ? 'monthly spend budget' : 'configured limit';
        if (effectivePct >= 1.0) {
          final key = '${id.id}_limit_reached';
          if (_canFire(key, now)) {
            _lastTriggered[key] = now;
            alerts.add(
              UsageAlert(
                providerId: id,
                type: ActivityEventType.limitReached,
                severity: AlertSeverity.critical,
                title:
                    '${id.displayName} ${isBudget ? 'budget' : 'quota'} reached',
                message:
                    '${id.displayName} has reached ${(effectivePct * 100).toStringAsFixed(0)}% of its $subject.',
                usagePercent: effectivePct,
                triggeredAt: now,
              ),
            );
          }
        } else if (effectivePct >= threshold) {
          final key = '${id.id}_threshold';
          if (_canFire(key, now)) {
            _lastTriggered[key] = now;
            alerts.add(
              UsageAlert(
                providerId: id,
                type: ActivityEventType.thresholdWarning,
                severity: AlertSeverity.warning,
                title:
                    '${id.displayName} approaching ${isBudget ? 'budget' : 'limit'}',
                message:
                    '${id.displayName} is at ${(effectivePct * 100).toStringAsFixed(0)}% of its $subject (threshold ${(settings.alertThreshold * 100).toStringAsFixed(0)}%).',
                usagePercent: effectivePct,
                triggeredAt: now,
              ),
            );
          }
        }
      }
    }

    for (final entry in errors.entries) {
      final id = entry.key;
      if (!settings.isProviderEnabled(id) || !settings.isAlertEnabledFor(id)) {
        continue;
      }
      final msg = entry.value;
      final isAuth = msg.toLowerCase().contains('auth') ||
          msg.toLowerCase().contains('401') ||
          msg.toLowerCase().contains('credential');
      final key = '${id.id}_${isAuth ? 'auth' : 'conn'}';
      if (_canFire(key, now)) {
        _lastTriggered[key] = now;
        alerts.add(
          UsageAlert(
            providerId: id,
            type: isAuth
                ? ActivityEventType.authFailure
                : ActivityEventType.connectionFailure,
            severity: isAuth ? AlertSeverity.critical : AlertSeverity.warning,
            title: isAuth
                ? '${id.displayName} authentication failed'
                : '${id.displayName} sync error',
            message: msg,
            triggeredAt: now,
          ),
        );
      }
    }

    return alerts;
  }

  double? _maxPercent(double? a, double? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a >= b ? a : b;
  }

  double? _highestValidPercent(ProviderSnapshot s) {
    final values = <double>[];
    if (s.hasValidSessionLimit && s.sessionUsed != null) {
      values.add(s.sessionPercent);
    }
    if (s.hasValidWeeklyLimit && s.weeklyUsed != null) {
      values.add(s.weeklyPercent);
    }
    if (s.hasValidMonthlyLimit && s.monthlyUsed != null) {
      values.add(s.monthlyPercent);
    }
    if (values.isEmpty) return null;
    values.sort();
    return values.last;
  }

  bool _canFire(String key, DateTime now) {
    final prev = _lastTriggered[key];
    if (prev == null) return true;
    return now.difference(prev) >= cooldown;
  }

  void clearCooldowns() => _lastTriggered.clear();
}
