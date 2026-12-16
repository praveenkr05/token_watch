import 'package:token_watch/domain/entities/data_freshness.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';

class ProviderModel {
  final String id;
  final String name;
  final bool isEnabled;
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
  final Map<String, Map<String, dynamic>> modelBreakdown;
  final int? rateLimitRemaining;
  final int? rateLimitTotal;
  final DateTime? rateLimitReset;
  final DateTime? lastReset;
  final DateTime? lastSync;
  final String? sourceUsed;
  final double? estimatedCost;
  final bool costIsEstimated;
  final String currency;
  final String freshness;
  final String? statusMessage;

  ProviderModel({
    required this.id,
    required this.name,
    required this.isEnabled,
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
    this.lastSync,
    this.sourceUsed,
    this.estimatedCost,
    this.costIsEstimated = true,
    this.currency = 'USD',
    this.freshness = 'cached',
    this.statusMessage,
  });

  ProviderSnapshot toEntity() {
    final providerId = ProviderId.values.firstWhere(
      (e) => e.id == id,
      orElse: () => ProviderId.openai,
    );
    final breakdown = <String, ModelUsage>{};
    for (final entry in modelBreakdown.entries) {
      breakdown[entry.key] = ModelUsage.fromJson(entry.value);
    }
    final parsedFreshness = DataFreshness.values.firstWhere(
      (e) => e.name == freshness,
      orElse: () => DataFreshness.cached,
    );
    return ProviderSnapshot(
      providerId: providerId,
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
      modelBreakdown: breakdown,
      rateLimitRemaining: rateLimitRemaining,
      rateLimitTotal: rateLimitTotal,
      rateLimitReset: rateLimitReset,
      lastReset: lastReset,
      fetchedAt: lastSync,
      sourceUsed: sourceUsed,
      estimatedCost: estimatedCost,
      costIsEstimated: costIsEstimated,
      currency: currency,
      freshness: parsedFreshness == DataFreshness.live
          ? DataFreshness.cached
          : parsedFreshness,
      statusMessage: statusMessage,
    );
  }

  factory ProviderModel.fromEntity(ProviderSnapshot snapshot) {
    return ProviderModel(
      id: snapshot.providerId.id,
      name: snapshot.providerId.displayName,
      isEnabled: true,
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
      modelBreakdown: snapshot.modelBreakdown.map(
        (k, v) => MapEntry(k, v.toJson()),
      ),
      rateLimitRemaining: snapshot.rateLimitRemaining,
      rateLimitTotal: snapshot.rateLimitTotal,
      rateLimitReset: snapshot.rateLimitReset,
      lastReset: snapshot.lastReset,
      lastSync: snapshot.fetchedAt,
      sourceUsed: snapshot.sourceUsed,
      estimatedCost: snapshot.estimatedCost,
      costIsEstimated: snapshot.costIsEstimated,
      currency: snapshot.currency,
      freshness: snapshot.freshness.name,
      statusMessage: snapshot.statusMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'isEnabled': isEnabled,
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
      'modelBreakdown': modelBreakdown,
      'rateLimitRemaining': rateLimitRemaining,
      'rateLimitTotal': rateLimitTotal,
      'rateLimitReset': rateLimitReset?.toIso8601String(),
      'lastReset': lastReset?.toIso8601String(),
      'lastSync': lastSync?.toIso8601String(),
      'sourceUsed': sourceUsed,
      'estimatedCost': estimatedCost,
      'costIsEstimated': costIsEstimated,
      'currency': currency,
      'freshness': freshness,
      'statusMessage': statusMessage,
    };
  }

  factory ProviderModel.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['modelBreakdown'];
    final breakdown = <String, Map<String, dynamic>>{};
    if (rawBreakdown is Map) {
      for (final entry in rawBreakdown.entries) {
        if (entry.value is Map) {
          breakdown[entry.key.toString()] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
    }
    return ProviderModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      isEnabled: json['isEnabled'] as bool? ?? true,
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
          ? DateTime.tryParse(json['rateLimitReset'] as String)
          : null,
      lastReset: json['lastReset'] != null
          ? DateTime.tryParse(json['lastReset'] as String)
          : null,
      lastSync: json['lastSync'] != null
          ? DateTime.tryParse(json['lastSync'] as String)
          : null,
      sourceUsed: json['sourceUsed'] as String?,
      estimatedCost: (json['estimatedCost'] as num?)?.toDouble(),
      costIsEstimated: json['costIsEstimated'] as bool? ?? true,
      currency: json['currency'] as String? ?? 'USD',
      freshness: json['freshness'] as String? ?? 'cached',
      statusMessage: json['statusMessage'] as String?,
    );
  }
}
