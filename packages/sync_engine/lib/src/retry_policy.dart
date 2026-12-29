import 'dart:math';

/// Waiting time before retrying after a temporary failure.
///
/// Exponential backoff with full jitter: a random time between zero and
/// `base × 2^(attempts − 1)`, never above [max]. The randomness keeps many
/// phones from retrying at the same moment when the server comes back.
final class RetryPolicy {
  new({
    this.base = const Duration(seconds: 2),
    this.max = const Duration(minutes: 5),
    Random? random,
  }) : _random = random ?? Random();

  final Duration base;
  final Duration max;
  final Random _random;

  /// Upper limit of the wait after the attempt number [attempts].
  Duration ceilingFor(int attempts) {
    final exponent = (attempts < 1 ? 0 : attempts - 1).clamp(0, 30);
    final ceiling = base.inMilliseconds * (1 << exponent);
    return Duration(milliseconds: min(ceiling, max.inMilliseconds));
  }

  Duration delayFor(int attempts) {
    final ceiling = ceilingFor(attempts).inMilliseconds;
    return Duration(milliseconds: _random.nextInt(ceiling + 1));
  }
}
