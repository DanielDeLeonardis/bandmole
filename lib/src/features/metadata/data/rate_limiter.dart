import 'dart:async';

typedef RateLimiterClock = DateTime Function();
typedef RateLimiterSleep = Future<void> Function(Duration duration);

class RequestRateLimiter {
  RequestRateLimiter({
    this.minInterval = const Duration(milliseconds: 1100),
    RateLimiterClock? now,
    RateLimiterSleep? sleep,
  }) : _now = now ?? DateTime.now,
       _sleep = sleep ?? Future<void>.delayed;

  final Duration minInterval;
  final RateLimiterClock _now;
  final RateLimiterSleep _sleep;

  DateTime? _lastRequestAt;
  Future<void> _queue = Future<void>.value();

  Future<T> schedule<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        final last = _lastRequestAt;
        if (last != null) {
          final elapsed = _now().difference(last);
          if (elapsed < minInterval) {
            await _sleep(minInterval - elapsed);
          }
        }
        _lastRequestAt = _now();
        final result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}
