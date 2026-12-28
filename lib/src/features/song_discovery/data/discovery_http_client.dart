import 'dart:async';
import 'dart:typed_data';

import 'package:bandmole/src/core/app_version.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Response payload returned by [DiscoveryHttpClient.get].
class DiscoveryHttpResponse {
  const DiscoveryHttpResponse({
    required this.statusCode,
    required this.bytes,
    this.etag,
    this.notModified = false,
  });

  final int statusCode;
  final Uint8List bytes;
  final String? etag;
  final bool notModified;
}

/// Respectful, rate-limited HTTP client for online ChordPro discovery.
///
/// Enforces `>= 1000 ms` spacing via [RequestRateLimiter], sends a polite
/// `User-Agent` on native targets (omitted on Web for Fetch compliance),
/// honors `Retry-After` (`1–5 s`) with a single bounded retry on `429`/`503`,
/// supports `If-None-Match` ETags (`304 Not Modified`), and enforces streaming
/// response size caps before buffering unbounded payloads into memory.
class DiscoveryHttpClient {
  DiscoveryHttpClient({
    http.Client? client,
    RequestRateLimiter? rateLimiter,
    this.timeout = const Duration(seconds: 15),
    this.maxResponseBytes = 4 * 1024 * 1024,
    this.omitUserAgentHeader = kIsWeb,
    this.userAgent =
        'BandMole/$kBandMoleAppVersion (https://github.com/DanielDeLeonardis/bandmole)',
    Future<void> Function(Duration)? retrySleep,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _rateLimiter =
           rateLimiter ??
           RequestRateLimiter(minInterval: const Duration(milliseconds: 1100)),
       _retrySleep = retrySleep ?? Future<void>.delayed;

  final http.Client _client;
  final bool _ownsClient;
  final RequestRateLimiter _rateLimiter;
  final Duration timeout;
  final int maxResponseBytes;
  final bool omitUserAgentHeader;
  final String userAgent;
  final Future<void> Function(Duration) _retrySleep;

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Future<DiscoveryHttpResponse> get(
    Uri uri, {
    String? ifNoneMatch,
    String accept = '*/*',
    int? maxBytes,
  }) async {
    final limit = maxBytes ?? maxResponseBytes;
    final headers = <String, String>{
      'Accept': accept,
      if (!omitUserAgentHeader) 'User-Agent': userAgent,
      if (ifNoneMatch != null && ifNoneMatch.isNotEmpty)
        'If-None-Match': ifNoneMatch,
    };

    var attempts = 0;
    while (true) {
      attempts++;
      final http.StreamedResponse streamed;
      try {
        streamed = await _rateLimiter.schedule(() {
          final request = http.Request('GET', uri)..headers.addAll(headers);
          return _client.send(request).timeout(timeout);
        });
      } on TimeoutException catch (error) {
        throw DiscoveryException(
          DiscoveryErrorCode.networkError,
          'Request timed out: ${error.message ?? uri.host}',
        );
      } on http.ClientException catch (error) {
        throw _mapClientException(error);
      } catch (error) {
        throw DiscoveryException(
          DiscoveryErrorCode.networkError,
          error.toString(),
        );
      }

      if (streamed.statusCode == 304) {
        _discardStream(streamed.stream);
        return DiscoveryHttpResponse(
          statusCode: 304,
          bytes: Uint8List(0),
          etag: streamed.headers['etag'] ?? ifNoneMatch,
          notModified: true,
        );
      }

      if ((streamed.statusCode == 429 || streamed.statusCode == 503) &&
          attempts == 1) {
        _discardStream(streamed.stream);
        final retrySeconds = _parseRetryAfterSeconds(
          streamed.headers['retry-after'],
        );
        await _retrySleep(Duration(seconds: retrySeconds));
        continue;
      }

      if (streamed.statusCode == 429 || streamed.statusCode == 503) {
        _discardStream(streamed.stream);
        throw DiscoveryException(
          DiscoveryErrorCode.rateLimited,
          'HTTP ${streamed.statusCode} from ${uri.host}',
        );
      }
      if (streamed.statusCode == 404) {
        _discardStream(streamed.stream);
        throw DiscoveryException(
          DiscoveryErrorCode.notFound,
          'Not found (404): $uri',
        );
      }
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        _discardStream(streamed.stream);
        throw DiscoveryException(
          DiscoveryErrorCode.networkError,
          'HTTP ${streamed.statusCode} from ${uri.host}',
        );
      }

      final declaredLength = streamed.contentLength;
      if (declaredLength != null && declaredLength > limit) {
        _discardStream(streamed.stream);
        throw DiscoveryException(
          DiscoveryErrorCode.fileTooLarge,
          'Response exceeded $limit bytes.',
        );
      }

      final bytes = await _readCappedBytes(
        streamed.stream,
        limit: limit,
        host: uri.host,
      );
      return DiscoveryHttpResponse(
        statusCode: streamed.statusCode,
        bytes: bytes,
        etag: streamed.headers['etag'],
      );
    }
  }

  Future<Uint8List> _readCappedBytes(
    http.ByteStream stream, {
    required int limit,
    required String host,
  }) async {
    final builder = BytesBuilder(copy: false);
    final completer = Completer<Uint8List>();
    late final StreamSubscription<List<int>> sub;

    sub = stream.listen(
      (chunk) {
        if (builder.length + chunk.length > limit) {
          sub.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              DiscoveryException(
                DiscoveryErrorCode.fileTooLarge,
                'Response exceeded $limit bytes.',
              ),
            );
          }
          return;
        }
        builder.add(chunk);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          if (error is http.ClientException) {
            completer.completeError(_mapClientException(error));
          } else {
            completer.completeError(
              DiscoveryException(
                DiscoveryErrorCode.networkError,
                error.toString(),
              ),
            );
          }
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(builder.takeBytes());
        }
      },
      cancelOnError: true,
    );

    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException catch (error) {
      await sub.cancel();
      throw DiscoveryException(
        DiscoveryErrorCode.networkError,
        'Request timed out: ${error.message ?? host}',
      );
    }
  }

  void _discardStream(http.ByteStream stream) {
    try {
      final sub = stream.listen((_) {}, onError: (_, _) {});
      unawaited(sub.cancel().catchError((_) {}));
    } catch (_) {
      // Ignore cleanup errors on already-closed streams.
    }
  }

  DiscoveryException _mapClientException(http.ClientException error) {
    final msg = error.message;
    final lower = msg.toLowerCase();
    final isWebCors =
        omitUserAgentHeader &&
        (lower.contains('xmlhttprequest') ||
            lower.contains('failed to fetch') ||
            lower.contains('cors'));
    return DiscoveryException(
      isWebCors
          ? DiscoveryErrorCode.corsBlocked
          : DiscoveryErrorCode.networkError,
      msg,
    );
  }

  static int _parseRetryAfterSeconds(String? header) {
    final parsed = int.tryParse(header?.trim() ?? '');
    if (parsed == null) return 2;
    return parsed.clamp(1, 5);
  }
}
