import 'dart:convert';

import '../entities/provider_id.dart';
import '../entities/provider_snapshot.dart';

class DailyUsagePoint {
  final DateTime date;
  final int totalTokens;
  final int inputTokens;
  final int outputTokens;
  final double cost;

  const DailyUsagePoint({
    required this.date,
    required this.totalTokens,
    required this.inputTokens,
    required this.outputTokens,
    required this.cost,
  });
}

class AnalyticsSummary {
  final int totalTokens;
  final int inputTokens;
  final int outputTokens;
  final int cachedTokens;
  final int totalRequests;
  final double totalCost;
  final bool hasAuthoritativeCost;
  final bool hasEstimatedCost;
  final Map<ProviderId, int> tokensByProvider;
  final Map<ProviderId, double> costByProvider;
  final Map<String, ModelUsage> modelBreakdown;
  final List<DailyUsagePoint> dailySeries;
  final DateTime? peakDate;
  final int peakTokens;
  final double? periodDeltaPercent;
  final String? anomalyMessage;
  final List<ProviderId> syncedProviders;

  const AnalyticsSummary({
    this.totalTokens = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cachedTokens = 0,
    this.totalRequests = 0,
    this.totalCost = 0.0,
    this.hasAuthoritativeCost = false,
    this.hasEstimatedCost = false,
    this.tokensByProvider = const {},
    this.costByProvider = const {},
    this.modelBreakdown = const {},
    this.dailySeries = const [],
    this.peakDate,
    this.peakTokens = 0,
    this.periodDeltaPercent,
    this.anomalyMessage,
    this.syncedProviders = const [],
  });

  bool get hasData =>
      totalTokens > 0 ||
      totalCost > 0 ||
      tokensByProvider.isNotEmpty ||
      costByProvider.isNotEmpty ||
      dailySeries.isNotEmpty;

  bool get hasSyncedProviders => syncedProviders.isNotEmpty;
}

class AnalyticsService {
  /// Computes analytics strictly from real persisted history & live snapshots.
  /// Never fabricates data points when history is empty.
  AnalyticsSummary computeSummary({
    required List<ProviderSnapshot> history,
    required Map<ProviderId, ProviderSnapshot> currentSnapshots,
    required DateTime from,
    required DateTime to,
  }) {
    final inRange = history.where((s) {
      final ts = s.fetchedAt;
      if (ts == null) return false;
      return !ts.isBefore(from) && !ts.isAfter(to);
    }).toList();

    // Latest snapshot per provider within range (or current if in range)
    final latestByProvider = <ProviderId, ProviderSnapshot>{};
    for (final snap in inRange) {
      final prev = latestByProvider[snap.providerId];
      if (prev == null ||
          (snap.fetchedAt != null &&
              prev.fetchedAt != null &&
              snap.fetchedAt!.isAfter(prev.fetchedAt!))) {
        latestByProvider[snap.providerId] = snap;
      }
    }
    for (final entry in currentSnapshots.entries) {
      final snap = entry.value;
      if (!snap.hasData) continue;
      final ts = snap.fetchedAt;
      if (ts != null && !ts.isBefore(from) && !ts.isAfter(to)) {
        final prev = latestByProvider[entry.key];
        if (prev == null ||
            (prev.fetchedAt != null && ts.isAfter(prev.fetchedAt!))) {
          latestByProvider[entry.key] = snap;
        }
      }
    }

    int totalTokens = 0;
    int inputTokens = 0;
    int outputTokens = 0;
    int cachedTokens = 0;
    int totalRequests = 0;
    double totalCost = 0.0;
    bool hasAuthoritativeCost = false;
    bool hasEstimatedCost = false;

    final tokensByProvider = <ProviderId, int>{};
    final costByProvider = <ProviderId, double>{};
    final modelBreakdown = <String, ModelUsage>{};

    for (final entry in latestByProvider.entries) {
      final id = entry.key;
      final s = entry.value;

      final tokens = _bestTokenTotal(s);
      if (tokens > 0) {
        tokensByProvider[id] = tokens;
        totalTokens += tokens;
      }

      inputTokens += s.inputTokens ?? 0;
      outputTokens += s.outputTokens ?? 0;
      cachedTokens += s.cachedTokens ?? 0;
      totalRequests += s.requestCount ?? 0;

      if (s.estimatedCost != null) {
        costByProvider[id] = s.estimatedCost!;
        totalCost += s.estimatedCost!;
        if (s.costIsEstimated) {
          hasEstimatedCost = true;
        } else {
          hasAuthoritativeCost = true;
        }
      }

      for (final mEntry in s.modelBreakdown.entries) {
        final prev = modelBreakdown[mEntry.key];
        final cur = mEntry.value;
        modelBreakdown[mEntry.key] = ModelUsage(
          model: cur.model,
          inputTokens: (prev?.inputTokens ?? 0) + cur.inputTokens,
          outputTokens: (prev?.outputTokens ?? 0) + cur.outputTokens,
          cachedTokens: (prev?.cachedTokens ?? 0) + cur.cachedTokens,
          requests: (prev?.requests ?? 0) + cur.requests,
          cost: (prev?.cost ?? 0.0) + (cur.cost ?? 0.0),
        );
      }
    }

    // Aggregate daily time series using the latest snapshot per provider per day
    final dayProviderLatest = <DateTime, Map<ProviderId, ProviderSnapshot>>{};
    for (final snap in [...inRange, ...latestByProvider.values]) {
      final ts = snap.fetchedAt;
      if (ts == null || !snap.hasData) continue;
      if (ts.isBefore(from) || ts.isAfter(to)) continue;
      final day = DateTime(ts.year, ts.month, ts.day);
      final map = dayProviderLatest.putIfAbsent(day, () => {});
      final prev = map[snap.providerId];
      if (prev == null ||
          (prev.fetchedAt != null && ts.isAfter(prev.fetchedAt!))) {
        map[snap.providerId] = snap;
      }
    }

    final sortedDays = dayProviderLatest.keys.toList()..sort();
    final dailySeries = <DailyUsagePoint>[];
    DateTime? peakDate;
    int peakTokens = 0;

    for (final day in sortedDays) {
      int dayTotal = 0;
      int dayIn = 0;
      int dayOut = 0;
      double dayCost = 0.0;
      for (final snap in dayProviderLatest[day]!.values) {
        final t = snap.sessionUsed ?? _bestTokenTotal(snap);
        dayTotal += t;
        dayIn += snap.inputTokens ?? 0;
        dayOut += snap.outputTokens ?? 0;
        dayCost += snap.estimatedCost ?? 0.0;
      }
      if (dayTotal > peakTokens) {
        peakTokens = dayTotal;
        peakDate = day;
      }
      dailySeries.add(
        DailyUsagePoint(
          date: day,
          totalTokens: dayTotal,
          inputTokens: dayIn,
          outputTokens: dayOut,
          cost: dayCost,
        ),
      );
    }

    // Period-over-period comparison against immediately preceding window
    final windowDuration = to.difference(from);
    final prevFrom = from.subtract(windowDuration);
    final prevHistory = history.where((s) {
      final ts = s.fetchedAt;
      if (ts == null) return false;
      return !ts.isBefore(prevFrom) && ts.isBefore(from);
    }).toList();

    double? periodDeltaPercent;
    if (prevHistory.isNotEmpty) {
      final prevLatest = <ProviderId, ProviderSnapshot>{};
      for (final snap in prevHistory) {
        final prev = prevLatest[snap.providerId];
        if (prev == null ||
            (snap.fetchedAt != null &&
                prev.fetchedAt != null &&
                snap.fetchedAt!.isAfter(prev.fetchedAt!))) {
          prevLatest[snap.providerId] = snap;
        }
      }
      final prevTokens = prevLatest.values.fold<int>(
        0,
        (sum, s) => sum + _bestTokenTotal(s),
      );
      if (prevTokens > 0) {
        periodDeltaPercent = ((totalTokens - prevTokens) / prevTokens) * 100.0;
      }
    }

    // Usage anomaly detection when at least 3 daily points exist
    String? anomalyMessage;
    if (dailySeries.length >= 3) {
      final prior = dailySeries.sublist(0, dailySeries.length - 1);
      final avg =
          prior.fold<int>(0, (s, p) => s + p.totalTokens) / prior.length;
      final latestDay = dailySeries.last;
      if (avg > 0 && latestDay.totalTokens > avg * 2.0) {
        final ratio = (latestDay.totalTokens / avg).toStringAsFixed(1);
        anomalyMessage =
            'Latest daily usage is ${ratio}x higher than your ${prior.length}-day average.';
      }
    }

    return AnalyticsSummary(
      totalTokens: totalTokens,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      cachedTokens: cachedTokens,
      totalRequests: totalRequests,
      totalCost: totalCost,
      hasAuthoritativeCost: hasAuthoritativeCost,
      hasEstimatedCost: hasEstimatedCost,
      tokensByProvider: tokensByProvider,
      costByProvider: costByProvider,
      modelBreakdown: modelBreakdown,
      dailySeries: dailySeries,
      peakDate: peakDate,
      peakTokens: peakTokens,
      periodDeltaPercent: periodDeltaPercent,
      anomalyMessage: anomalyMessage,
      syncedProviders: latestByProvider.keys.toList(),
    );
  }

  int _bestTokenTotal(ProviderSnapshot s) {
    if (s.monthlyUsed != null && s.monthlyUsed! > 0) return s.monthlyUsed!;
    if (s.weeklyUsed != null && s.weeklyUsed! > 0) return s.weeklyUsed!;
    if (s.sessionUsed != null && s.sessionUsed! > 0) return s.sessionUsed!;
    final inOut = (s.inputTokens ?? 0) + (s.outputTokens ?? 0);
    return inOut;
  }

  /// Exports historical snapshots as CSV.
  String exportCsv(List<ProviderSnapshot> history) {
    final buf = StringBuffer();
    buf.writeln(
      'timestamp,provider,session_used,weekly_used,monthly_used,input_tokens,output_tokens,cached_tokens,requests,cost,cost_estimated,freshness,source',
    );
    for (final s in history) {
      buf.writeln(
        [
          s.fetchedAt?.toIso8601String() ?? '',
          s.providerId.id,
          s.sessionUsed ?? '',
          s.weeklyUsed ?? '',
          s.monthlyUsed ?? '',
          s.inputTokens ?? '',
          s.outputTokens ?? '',
          s.cachedTokens ?? '',
          s.requestCount ?? '',
          s.estimatedCost?.toStringAsFixed(6) ?? '',
          s.costIsEstimated,
          s.freshness.name,
          s.sourceUsed ?? '',
        ].join(','),
      );
    }
    return buf.toString();
  }

  /// Exports historical snapshots as formatted JSON.
  String exportJson(List<ProviderSnapshot> history) {
    final list = history.map((s) => s.toJson()).toList();
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'count': list.length,
      'records': list,
    });
  }
}
