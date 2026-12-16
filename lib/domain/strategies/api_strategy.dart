import 'dart:async';

import 'package:token_watch/data/errors.dart';
import '../entities/fetch_context.dart';
import '../entities/provider_snapshot.dart';
import '../entities/source_mode.dart';
import 'fetch_strategy.dart';

typedef ApiFetchCallback = Future<ProviderSnapshot> Function(
    FetchContext context);

class ApiStrategy extends FetchStrategy {
  final ApiFetchCallback? _fetcher;

  ApiStrategy({ApiFetchCallback? fetcher}) : _fetcher = fetcher;

  @override
  String get id => 'api';

  @override
  SourceMode get mode => SourceMode.api;

  @override
  bool isAvailable(FetchContext context) {
    final hasKey =
        (context.credentials['api_key']?.trim().isNotEmpty ?? false) ||
            (context.credentials['apiKey']?.trim().isNotEmpty ?? false) ||
            (context.credentials['github_token']?.trim().isNotEmpty ?? false) ||
            (context.credentials['token']?.trim().isNotEmpty ?? false);
    return hasKey;
  }

  @override
  Future<ProviderSnapshot> fetch(FetchContext context) async {
    final fetcher = _fetcher;
    if (fetcher != null) {
      return fetcher(context);
    }
    return ProviderSnapshot.empty(context.providerId);
  }

  @override
  bool shouldFallback(Object error, FetchContext context) {
    // Never mask authentication/configuration errors with stale cache
    if (error is AuthError ||
        error is AuthorizationError ||
        error is ConfigurationError) {
      return false;
    }
    final msg = error.toString().toLowerCase();
    if (msg.contains('auth') ||
        msg.contains('unauthorized') ||
        msg.contains('forbidden') ||
        msg.contains('401')) {
      return false;
    }
    return true;
  }
}
