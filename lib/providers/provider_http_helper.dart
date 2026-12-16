import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:token_watch/data/errors.dart';

/// Shared HTTP execution, credential redaction, and error-mapping helper.
class ProviderHttpHelper {
  static const Duration defaultTimeout = Duration(seconds: 15);

  static final RegExp _secretPattern = RegExp(
    r'(Bearer\s+[A-Za-z0-9\-._~+/]+=*|sk-[A-Za-z0-9\-_]{8,}|AIza[0-9A-Za-z\-_]{10,}|ghp_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,})',
    caseSensitive: false,
  );

  /// Redacts any accidental secret/token substrings from error messages.
  static String sanitizeMessage(String raw) {
    return raw.replaceAll(_secretPattern, '[REDACTED]');
  }

  static Future<http.Response> getWithRetry(
    http.Client client,
    Uri uri, {
    required Map<String, String> headers,
    Duration timeout = defaultTimeout,
    int maxRetries = 2,
  }) =>
      _executeWithRetry(
        () => client.get(uri, headers: headers).timeout(timeout),
        timeout: timeout,
        maxRetries: maxRetries,
      );

  static Future<http.Response> postWithRetry(
    http.Client client,
    Uri uri, {
    required Map<String, String> headers,
    Object? body,
    Duration timeout = defaultTimeout,
    int maxRetries = 2,
  }) =>
      _executeWithRetry(
        () => client.post(uri, headers: headers, body: body).timeout(timeout),
        timeout: timeout,
        maxRetries: maxRetries,
      );

  static Future<http.Response> _executeWithRetry(
    Future<http.Response> Function() send, {
    required Duration timeout,
    required int maxRetries,
  }) async {
    int attempt = 0;
    while (true) {
      attempt++;
      try {
        final response = await send();

        if (response.statusCode == 429 && attempt <= maxRetries) {
          final retryAfter = _parseRetryAfter(response.headers);
          final wait = retryAfter ?? Duration(milliseconds: 400 * attempt);
          if (wait <= const Duration(seconds: 5)) {
            await Future<void>.delayed(wait);
            continue;
          }
        }

        if (response.statusCode >= 500 && attempt <= maxRetries) {
          await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
          continue;
        }

        return response;
      } on TimeoutException catch (e) {
        if (attempt > maxRetries) {
          throw TimeoutError(
            'Request timed out after ${timeout.inSeconds}s',
            userMessage:
                'The provider took too long to respond. Please try again.',
            cause: e,
          );
        }
        await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
      } on SocketException catch (e) {
        throw NetworkError(
          'Network connection failed',
          userMessage:
              'Unable to reach provider. Check your internet connection.',
          cause: e,
        );
      } on http.ClientException catch (e) {
        throw NetworkError(
          'HTTP client error: ${sanitizeMessage(e.message)}',
          userMessage: 'Network error while contacting provider.',
          cause: e,
        );
      }
    }
  }

  static void throwIfError(
    http.Response response, {
    required String providerName,
  }) {
    final code = response.statusCode;
    if (code >= 200 && code < 300) return;

    if (code == 401) {
      throw AuthError(
        code,
        '$providerName authentication failed (401)',
        userMessage: 'Invalid or expired $providerName credentials.',
      );
    }
    if (code == 403) {
      throw AuthorizationError(
        code,
        '$providerName access forbidden (403)',
        userMessage:
            'Your $providerName credentials lack permission for this endpoint.',
      );
    }
    if (code == 429) {
      final retryAfter = _parseRetryAfter(response.headers);
      throw RateLimitError(
        code,
        '$providerName rate limit exceeded (429)',
        retryAfter: retryAfter,
        userMessage:
            '$providerName rate limit reached. Please wait before refreshing.',
      );
    }
    if (code >= 500) {
      throw ServerError(
        code,
        '$providerName server error ($code)',
        userMessage: '$providerName is temporarily unavailable (HTTP $code).',
      );
    }

    String detail = 'HTTP $code';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final err = decoded['error'];
        if (err is Map && err['message'] is String) {
          detail = sanitizeMessage(err['message'] as String);
        } else if (decoded['message'] is String) {
          detail = sanitizeMessage(decoded['message'] as String);
        }
      }
    } catch (_) {}

    throw ApiError(
      code,
      '$providerName API error ($code): $detail',
      userMessage: '$providerName returned an error: $detail',
    );
  }

  static Map<String, dynamic> decodeJsonObject(http.Response response) {
    try {
      if (response.body.isEmpty) return {};
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw const ParseError('Unexpected JSON root type');
    } on ParseError {
      rethrow;
    } catch (e) {
      throw ParseError('Invalid JSON payload', cause: e);
    }
  }

  static Duration? _parseRetryAfter(Map<String, String> headers) {
    final raw = headers['retry-after'] ?? headers['Retry-After'];
    if (raw == null) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null && seconds >= 0) {
      return Duration(seconds: seconds);
    }
    return null;
  }
}
