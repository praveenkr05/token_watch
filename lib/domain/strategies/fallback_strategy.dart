import '../entities/data_freshness.dart';
import '../entities/fetch_context.dart';
import '../entities/provider_id.dart';
import '../entities/provider_snapshot.dart';
import '../entities/source_mode.dart';
import 'fetch_strategy.dart';

typedef CachedSnapshotLookup = Future<ProviderSnapshot?> Function(
    ProviderId id);

class FallbackStrategy extends FetchStrategy {
  final CachedSnapshotLookup? _cacheLookup;
  final Duration ttl;

  FallbackStrategy({
    CachedSnapshotLookup? cacheLookup,
    this.ttl = const Duration(minutes: 5),
  }) : _cacheLookup = cacheLookup;

  @override
  String get id => 'fallback';

  @override
  SourceMode get mode => SourceMode.fallback;

  @override
  bool isAvailable(FetchContext context) => _cacheLookup != null;

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final lookup = _cacheLookup;
    if (lookup == null) {
      return ProviderSnapshot.empty(context.providerId);
    }
    final cached = await lookup(context.providerId);
    if (cached == null) {
      throw StateError(
        'No cached snapshot available for ${context.providerId.id}',
      );
    }
    final effective = cached.effectiveFreshness(ttl);
    return cached.copyWith(
      freshness:
          effective == DataFreshness.live ? DataFreshness.cached : effective,
      sourceUsed: 'cache',
    );
  }
}
