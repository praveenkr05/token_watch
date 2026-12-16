import 'package:token_watch/data/datasources/local/hive_datasource.dart';
import 'package:token_watch/data/models/provider_model.dart';
import 'package:token_watch/data/models/usage_model.dart';
import 'package:token_watch/domain/entities/activity_event.dart';
import 'package:token_watch/domain/entities/provider_id.dart';
import 'package:token_watch/domain/entities/provider_snapshot.dart';
import 'package:token_watch/domain/repositories/provider_repository.dart';

class ProviderRepositoryImpl implements ProviderRepository {
  final HiveDatasource hiveDatasource;

  ProviderRepositoryImpl({required this.hiveDatasource});

  @override
  Future<void> saveSnapshot(ProviderSnapshot snapshot) async {
    final model = ProviderModel.fromEntity(snapshot);
    await hiveDatasource.saveSnapshot(model);
  }

  @override
  Future<ProviderSnapshot?> getCachedSnapshot(ProviderId id) async {
    final model = await hiveDatasource.getLatestSnapshot(id.id);
    return model?.toEntity();
  }

  @override
  Future<Map<ProviderId, ProviderSnapshot>> getAllCachedSnapshots() async {
    final models = await hiveDatasource.getAllLatestSnapshots();
    final map = <ProviderId, ProviderSnapshot>{};
    for (final model in models) {
      final entity = model.toEntity();
      map[entity.providerId] = entity;
    }
    return map;
  }

  @override
  Future<void> recordUsageHistory(ProviderSnapshot snapshot) async {
    if (!snapshot.hasData) return;
    final usage = UsageModel.fromEntity(snapshot);
    await hiveDatasource.saveUsage(usage);
  }

  @override
  Future<List<ProviderSnapshot>> getUsageHistory({
    ProviderId? providerId,
    DateTime? from,
    DateTime? to,
  }) async {
    final models = await hiveDatasource.getUsageHistory(
      providerId?.id,
      from: from,
      to: to,
    );
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<void> saveActivityEvent(ActivityEvent event) async {
    await hiveDatasource.saveActivityEvent(event);
  }

  @override
  Future<List<ActivityEvent>> getActivityEvents({int limit = 50}) async {
    return hiveDatasource.getActivityEvents(limit: limit);
  }

  @override
  Future<void> clearCache() async {
    await hiveDatasource.clearCache();
  }

  @override
  Future<void> clearUsageHistory() async {
    await hiveDatasource.clearUsageHistory();
  }

  @override
  Future<void> pruneHistoryOlderThan(Duration retention) async {
    await hiveDatasource.pruneHistoryOlderThan(retention);
  }
}
