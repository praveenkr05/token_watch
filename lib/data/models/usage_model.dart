import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';

class UsageModel {
  final String providerId;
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
  final double? estimatedCost;
  final bool costIsEstimated;
  final DateTime timestamp;
  final String sourceUsed;
  final String freshness;

  UsageModel({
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
    this.estimatedCost,
    this.costIsEstimated = true,
    required this.timestamp,
    required this.sourceUsed,
    this.freshness = 'cached',
  });

  ProviderSnapshot toEntity() {
    final id = ProviderId.values.firstWhere(
      (e) => e.id == providerId,
      orElse: () => ProviderId.openai,
    );
    return ProviderSnapshot(
      providerId: id,
      sessionUsed: sessionUsed,
      sessionLimit: sessionLimit,
      weeklyUsed: weeklyUsed,
      weeklyLimit: weeklyLimit,
      monthlyUsed: monthlyUsed,
      monthlyLimit: monthlyLimit,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      cachedTokens: cachedTokens,
      requestCount: requestCount,
      fetchedAt: timestamp,
      sourceUsed: sourceUsed,
      estimatedCost: estimatedCost,
      costIsEstimated: costIsEstimated,
      freshness: DataFreshness.values.firstWhere(
        (e) => e.name == freshness,
        orElse: () => DataFreshness.cached,
      ),
    );
  }

  factory UsageModel.fromEntity(ProviderSnapshot snapshot) {
    return UsageModel(
      providerId: snapshot.providerId.id,
      sessionUsed: snapshot.sessionUsed,
      sessionLimit: snapshot.sessionLimit,
      weeklyUsed: snapshot.weeklyUsed,
      weeklyLimit: snapshot.weeklyLimit,
      monthlyUsed: snapshot.monthlyUsed,
      monthlyLimit: snapshot.monthlyLimit,
      inputTokens: snapshot.inputTokens,
      outputTokens: snapshot.outputTokens,
      cachedTokens: snapshot.cachedTokens,
      requestCount: snapshot.requestCount,
      estimatedCost: snapshot.estimatedCost,
      costIsEstimated: snapshot.costIsEstimated,
      timestamp: snapshot.fetchedAt ?? DateTime.now(),
      sourceUsed: snapshot.sourceUsed ?? 'unknown',
      freshness: snapshot.freshness.name,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'providerId': providerId,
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
      'estimatedCost': estimatedCost,
      'costIsEstimated': costIsEstimated,
      'timestamp': timestamp.toIso8601String(),
      'sourceUsed': sourceUsed,
      'freshness': freshness,
    };
  }

  factory UsageModel.fromJson(Map<String, dynamic> json) {
    return UsageModel(
      providerId: json['providerId'] as String,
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
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble(),
      costIsEstimated: json['costIsEstimated'] as bool? ?? true,
      timestamp: DateTime.parse(json['timestamp'] as String),
      sourceUsed: json['sourceUsed'] as String? ?? 'unknown',
      freshness: json['freshness'] as String? ?? 'cached',
    );
  }
}
