import '../entities/activity_event.dart';
import '../entities/provider_id.dart';
import '../entities/provider_snapshot.dart';

/// Domain contract for persisting and retrieving provider snapshots,
/// usage history, and activity events.
abstract class ProviderRepository {
  Future<void> saveSnapshot(ProviderSnapshot snapshot);
  Future<ProviderSnapshot?> getCachedSnapshot(ProviderId id);
  Future<Map<ProviderId, ProviderSnapshot>> getAllCachedSnapshots();

  Future<void> recordUsageHistory(ProviderSnapshot snapshot);
  Future<List<ProviderSnapshot>> getUsageHistory({
    ProviderId? providerId,
    DateTime? from,
    DateTime? to,
  });

  Future<void> saveActivityEvent(ActivityEvent event);
  Future<List<ActivityEvent>> getActivityEvents({int limit = 50});

  Future<void> clearCache();
  Future<void> clearUsageHistory();
  Future<void> pruneHistoryOlderThan(Duration retention);
}
