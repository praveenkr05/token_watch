/// Freshness state of a provider snapshot or metric.
enum DataFreshness {
  live('Live', 'Fetched directly from provider API'),
  cached('Cached', 'Loaded from recent local cache'),
  stale('Stale', 'Cached data older than configured TTL'),
  estimated('Estimated', 'Derived from available usage metadata'),
  unavailable('Unavailable', 'Metric not exposed by provider API');

  final String label;
  final String description;

  const DataFreshness(this.label, this.description);
}
