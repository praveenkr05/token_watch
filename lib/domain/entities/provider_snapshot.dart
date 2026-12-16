import 'package:material_ui/material_ui.dart';
import 'data_freshness.dart';
import 'provider_id.dart';
import 'usage_level.dart';

/// Per-model token and cost breakdown within a provider snapshot.
@immutable
class ModelUsage {
  final String model;
  final int inputTokens;
  final int outputTokens;
  final int cachedTokens;
  final int requests;
  final double? cost;

  const ModelUsage({
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cachedTokens = 0,
    this.requests = 0,
    this.cost,
  });

  int get totalTokens => inputTokens + outputTokens;

  Map<String, dynamic> toJson() => {
        'model': model,
        'inputTokens': inputTokens,
        'outputTokens': outputTokens,
        'cachedTokens': cachedTokens,
        'requests': requests,
        'cost': cost,
      };

  factory ModelUsage.fromJson(Map<String, dynamic> json) => ModelUsage(
        model: json['model'] as String? ?? 'unknown',
        inputTokens: json['inputTokens'] as int? ?? 0,
        outputTokens: json['outputTokens'] as int? ?? 0,
        cachedTokens: json['cachedTokens'] as int? ?? 0,
        requests: json['requests'] as int? ?? 0,
        cost: (json['cost'] as num?)?.toDouble(),
      );
}

/// Immutable domain entity representing a normalized provider usage snapshot.
@immutable
class ProviderSnapshot {
  final ProviderId providerId;
  final int? sessionUsed;
  final int? sessionLimit;
  final int? weeklyUsed;
  final int? weeklyLimit;
  final int? monthlyUsed;
  final int? monthlyLimit;
  final int? inputTokens;
  final int? outputTokens;
  final int? cachedTokens;
  final int? requestCount;
  final Map<String, ModelUsage> modelBreakdown;
  final int? rateLimitRemaining;
  final int? rateLimitTotal;
  final DateTime? rateLimitReset;
  final DateTime? lastReset;
  final DateTime? fetchedAt;
  final String? sourceUsed;
  final double? estimatedCost;
  final bool costIsEstimated;
  final String currency;
  final DataFreshness freshness;
  final String? statusMessage;

  const ProviderSnapshot({
    required this.providerId,
    this.sessionUsed,
    this.sessionLimit,
    this.weeklyUsed,
    this.weeklyLimit,
    this.monthlyUsed,
    this.monthlyLimit,
    this.inputTokens,
    this.outputTokens,
    this.cachedTokens,
    this.requestCount,
    this.modelBreakdown = const {},
    this.rateLimitRemaining,
    this.rateLimitTotal,
    this.rateLimitReset,
    this.lastReset,
    this.fetchedAt,
    this.sourceUsed,
    this.estimatedCost,
    this.costIsEstimated = true,
    this.currency = 'USD',
    this.freshness = DataFreshness.live,
    this.statusMessage,
  });

  static const ProviderSnapshot emptyProvider = ProviderSnapshot(
    providerId: ProviderId.openai,
  );

  bool get hasValidSessionLimit => sessionLimit != null && sessionLimit! > 0;
  bool get hasValidWeeklyLimit => weeklyLimit != null && weeklyLimit! > 0;
  bool get hasValidMonthlyLimit => monthlyLimit != null && monthlyLimit! > 0;

  int? get sessionRemaining => hasValidSessionLimit && sessionUsed != null
      ? (sessionLimit! - sessionUsed!).clamp(0, sessionLimit!)
      : null;

  int? get weeklyRemaining => hasValidWeeklyLimit && weeklyUsed != null
      ? (weeklyLimit! - weeklyUsed!).clamp(0, weeklyLimit!)
      : null;

  int? get monthlyRemaining => hasValidMonthlyLimit && monthlyUsed != null
      ? (monthlyLimit! - monthlyUsed!).clamp(0, monthlyLimit!)
      : null;

  // Percentages as 0.0 - 1.0
  double get sessionPercent {
    if (sessionUsed == null || sessionLimit == null || sessionLimit == 0) {
      return 0.0;
    }
    final ratio = sessionUsed! / sessionLimit!;
    return ratio.clamp(0.0, 1.0);
  }

  double get weeklyPercent {
    if (weeklyUsed == null || weeklyLimit == null || weeklyLimit == 0) {
      return 0.0;
    }
    final ratio = weeklyUsed! / weeklyLimit!;
    return ratio.clamp(0.0, 1.0);
  }

  double get monthlyPercent {
    if (monthlyUsed == null || monthlyLimit == null || monthlyLimit == 0) {
      return 0.0;
    }
    final ratio = monthlyUsed! / monthlyLimit!;
    return ratio.clamp(0.0, 1.0);
  }

  UsageLevel get sessionLevel => UsageLevel.fromPercent(sessionPercent * 100);
  UsageLevel get weeklyLevel => UsageLevel.fromPercent(weeklyPercent * 100);
  UsageLevel get monthlyLevel => UsageLevel.fromPercent(monthlyPercent * 100);

  /// Computes effective freshness against a TTL.
  DataFreshness effectiveFreshness(Duration ttl) {
    if (freshness == DataFreshness.unavailable) {
      return DataFreshness.unavailable;
    }
    if (fetchedAt == null) return DataFreshness.unavailable;
    final age = DateTime.now().difference(fetchedAt!);
    if (age > ttl &&
        (freshness == DataFreshness.live ||
            freshness == DataFreshness.cached)) {
      return DataFreshness.stale;
    }
    return freshness;
  }

  bool get hasData =>
      sessionUsed != null ||
      sessionLimit != null ||
      weeklyUsed != null ||
      weeklyLimit != null ||
      monthlyUsed != null ||
      monthlyLimit != null ||
      inputTokens != null ||
      outputTokens != null ||
      requestCount != null ||
      modelBreakdown.isNotEmpty ||
      lastReset != null ||
      fetchedAt != null ||
      sourceUsed != null ||
      estimatedCost != null;

  ProviderSnapshot copyWith({
    ProviderId? providerId,
    int? sessionUsed,
    int? sessionLimit,
    int? weeklyUsed,
    int? weeklyLimit,
    int? monthlyUsed,
    int? monthlyLimit,
    int? inputTokens,
    int? outputTokens,
    int? cachedTokens,
    int? requestCount,
    Map<String, ModelUsage>? modelBreakdown,
    int? rateLimitRemaining,
    int? rateLimitTotal,
    DateTime? rateLimitReset,
    DateTime? lastReset,
    DateTime? fetchedAt,
    String? sourceUsed,
    double? estimatedCost,
    bool? costIsEstimated,
    String? currency,
    DataFreshness? freshness,
    String? statusMessage,
  }) {
    return ProviderSnapshot(
      providerId: providerId ?? this.providerId,
      sessionUsed: sessionUsed ?? this.sessionUsed,
      sessionLimit: sessionLimit ?? this.sessionLimit,
      weeklyUsed: weeklyUsed ?? this.weeklyUsed,
      weeklyLimit: weeklyLimit ?? this.weeklyLimit,
      monthlyUsed: monthlyUsed ?? this.monthlyUsed,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      inputTokens: inputTokens ?? this.inputTokens,
      outputTokens: outputTokens ?? this.outputTokens,
      cachedTokens: cachedTokens ?? this.cachedTokens,
      requestCount: requestCount ?? this.requestCount,
      modelBreakdown: modelBreakdown ?? this.modelBreakdown,
      rateLimitRemaining: rateLimitRemaining ?? this.rateLimitRemaining,
      rateLimitTotal: rateLimitTotal ?? this.rateLimitTotal,
      rateLimitReset: rateLimitReset ?? this.rateLimitReset,
      lastReset: lastReset ?? this.lastReset,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      sourceUsed: sourceUsed ?? this.sourceUsed,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      costIsEstimated: costIsEstimated ?? this.costIsEstimated,
      currency: currency ?? this.currency,
      freshness: freshness ?? this.freshness,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  factory ProviderSnapshot.empty(ProviderId id) {
    return ProviderSnapshot(
      providerId: id,
      freshness: DataFreshness.unavailable,
    );
  }

  factory ProviderSnapshot.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['modelBreakdown'];
    final breakdown = <String, ModelUsage>{};
    if (rawBreakdown is Map) {
      for (final entry in rawBreakdown.entries) {
        if (entry.value is Map) {
          breakdown[entry.key.toString()] = ModelUsage.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }

    return ProviderSnapshot(
      providerId: ProviderId.values.firstWhere(
        (e) => e.id == json['providerId'],
        orElse: () => ProviderId.openai,
      ),
      sessionUsed: json['sessionUsed'] as int?,
      sessionLimit: json['sessionLimit'] as int?,
      weeklyUsed: json['weeklyUsed'] as int?,
      weeklyLimit: json['weeklyLimit'] as int?,
      monthlyUsed: json['monthlyUsed'] as int?,
      monthlyLimit: json['monthlyLimit'] as int?,
      inputTokens: json['inputTokens'] as int?,
      outputTokens: json['outputTokens'] as int?,
      cachedTokens: json['cachedTokens'] as int?,
      requestCount: json['requestCount'] as int?,
      modelBreakdown: breakdown,
      rateLimitRemaining: json['rateLimitRemaining'] as int?,
      rateLimitTotal: json['rateLimitTotal'] as int?,
      rateLimitReset: json['rateLimitReset'] != null
          ? DateTime.parse(json['rateLimitReset'] as String)
          : null,
      lastReset: json['lastReset'] != null
          ? DateTime.parse(json['lastReset'] as String)
          : null,
      fetchedAt: json['fetchedAt'] != null
          ? DateTime.parse(json['fetchedAt'] as String)
          : null,
      sourceUsed: json['sourceUsed'] as String?,
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble(),
      costIsEstimated: json['costIsEstimated'] as bool? ?? true,
      currency: json['currency'] as String? ?? 'USD',
      freshness: DataFreshness.values.firstWhere(
        (e) => e.name == json['freshness'],
        orElse: () => DataFreshness.cached,
      ),
      statusMessage: json['statusMessage'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'providerId': providerId.id,
      'sessionUsed': sessionUsed,
      'sessionLimit': sessionLimit,
      'weeklyUsed': weeklyUsed,
      'weeklyLimit': weeklyLimit,
      'monthlyUsed': monthlyUsed,
      'monthlyLimit': monthlyLimit,
      'inputTokens': inputTokens,
      'outputTokens': outputTokens,
      'cachedTokens': cachedTokens,
      'requestCount': requestCount,
      'modelBreakdown': modelBreakdown.map((k, v) => MapEntry(k, v.toJson())),
      'rateLimitRemaining': rateLimitRemaining,
      'rateLimitTotal': rateLimitTotal,
      'rateLimitReset': rateLimitReset?.toIso8601String(),
      'lastReset': lastReset?.toIso8601String(),
      'fetchedAt': fetchedAt?.toIso8601String(),
      'sourceUsed': sourceUsed,
      'estimatedCost': estimatedCost,
      'costIsEstimated': costIsEstimated,
      'currency': currency,
      'freshness': freshness.name,
      'statusMessage': statusMessage,
    };
  }
}
