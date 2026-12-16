import 'package:hive_flutter/hive_flutter.dart';
import 'package:token_watch/data/models/provider_model.dart';
import 'package:token_watch/data/models/settings_model.dart';
import 'package:token_watch/data/models/usage_model.dart';
import 'package:token_watch/domain/entities/activity_event.dart';

class HiveDatasource {
  static const int currentSchemaVersion = 2;
  static const String _schemaVersionKey = '__schema_version__';
  static const String _settingsKey = 'settings';

  final Box providerBox;
  final Box usageBox;
  final Box settingsBox;
  final Box? activityBox;

  HiveDatasource({
    required this.providerBox,
    required this.usageBox,
    required this.settingsBox,
    this.activityBox,
  });

  /// Runs lightweight schema initialization and migration checks.
  Future<void> ensureSchemaMigrated() async {
    final version = settingsBox.get(_schemaVersionKey) as int? ?? 1;
    if (version < currentSchemaVersion) {
      await settingsBox.put(_schemaVersionKey, currentSchemaVersion);
    }
  }

  // Provider snapshot cache
  Future<void> saveSnapshot(ProviderModel model) async {
    await providerBox.put(model.id, model.toJson());
  }

  Future<ProviderModel?> getLatestSnapshot(String providerId) async {
    final items = <ProviderModel>[];
    for (final key in providerBox.keys) {
      final data = providerBox.get(key);
      if (data is Map && data['id'] == providerId) {
        try {
          items.add(ProviderModel.fromJson(Map<String, dynamic>.from(data)));
        } catch (_) {
          // Skip corrupt cache entries gracefully
        }
      }
    }
    if (items.isEmpty) return null;
    items.sort((a, b) {
      final ad = a.lastSync?.millisecondsSinceEpoch ?? 0;
      final bd = b.lastSync?.millisecondsSinceEpoch ?? 0;
      return ad.compareTo(bd);
    });
    return items.last;
  }

  Future<List<ProviderModel>> getAllLatestSnapshots() async {
    final result = <ProviderModel>[];
    for (final key in providerBox.keys) {
      final data = providerBox.get(key);
      if (data is Map) {
        try {
          result.add(ProviderModel.fromJson(Map<String, dynamic>.from(data)));
        } catch (_) {
          // Skip corrupt entries
        }
      }
    }
    return result;
  }

  // Historical usage records
  Future<List<UsageModel>> getUsageHistory(
    String? providerId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final all = <UsageModel>[];
    for (final key in usageBox.keys) {
      final data = usageBox.get(key);
      if (data is Map) {
        try {
          final model = UsageModel.fromJson(Map<String, dynamic>.from(data));
          if (providerId == null || model.providerId == providerId) {
            if (from != null && model.timestamp.isBefore(from)) continue;
            if (to != null && model.timestamp.isAfter(to)) continue;
            all.add(model);
          }
        } catch (_) {
          // Skip corrupt records
        }
      }
    }
    all.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return all;
  }

  Future<void> saveUsage(UsageModel model) async {
    final key = '${model.providerId}_${model.timestamp.millisecondsSinceEpoch}';
    await usageBox.put(key, model.toJson());
  }

  Future<void> pruneHistoryOlderThan(Duration retention) async {
    final cutoff = DateTime.now().subtract(retention);
    final keysToDelete = <dynamic>[];
    for (final key in usageBox.keys) {
      final data = usageBox.get(key);
      if (data is Map) {
        final tsRaw = data['timestamp'] as String?;
        final ts = tsRaw != null ? DateTime.tryParse(tsRaw) : null;
        if (ts != null && ts.isBefore(cutoff)) {
          keysToDelete.add(key);
        }
      }
    }
    if (keysToDelete.isNotEmpty) {
      await usageBox.deleteAll(keysToDelete);
    }
  }

  // Activity feed events
  Future<void> saveActivityEvent(ActivityEvent event) async {
    final box = activityBox;
    if (box == null) return;
    await box.put(
      '${event.timestamp.millisecondsSinceEpoch}_${event.id}',
      event.toJson(),
    );
    // Keep at most 200 recent activity events
    if (box.length > 200) {
      final sortedKeys = box.keys.toList()..sort();
      final overflow = sortedKeys.length - 200;
      if (overflow > 0) {
        await box.deleteAll(sortedKeys.take(overflow));
      }
    }
  }

  Future<List<ActivityEvent>> getActivityEvents({int limit = 50}) async {
    final box = activityBox;
    if (box == null) return [];
    final events = <ActivityEvent>[];
    for (final key in box.keys) {
      final data = box.get(key);
      if (data is Map) {
        try {
          events.add(ActivityEvent.fromJson(Map<String, dynamic>.from(data)));
        } catch (_) {}
      }
    }
    events.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (events.length > limit) {
      return events.sublist(0, limit);
    }
    return events;
  }

  // Settings
  Future<SettingsModel?> getSettings() async {
    final data = settingsBox.get(_settingsKey);
    if (data == null || data is! Map) return null;
    try {
      return SettingsModel.fromJson(Map<String, dynamic>.from(data));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSettings(SettingsModel model) async {
    await settingsBox.put(_settingsKey, model.toJson());
  }

  Future<void> clearCache() async {
    await providerBox.clear();
  }

  Future<void> clearUsageHistory() async {
    await usageBox.clear();
    await activityBox?.clear();
  }

  Future<void> clearAllData() async {
    await providerBox.clear();
    await usageBox.clear();
    await activityBox?.clear();
    await settingsBox.clear();
  }

  Future<void> close() async {
    await Hive.close();
  }
}
