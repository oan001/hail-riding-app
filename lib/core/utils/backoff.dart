import 'dart:math';

class ExponentialBackoff {
  ExponentialBackoff({
    this.initial = const Duration(milliseconds: 500),
    this.max = const Duration(seconds: 15),
    this.factor = 2,
    this.jitter = 0.2,
    Random? random,
  }) : _random = random ?? Random();

  final Duration initial;
  final Duration max;
  final double factor;
  final double jitter;
  final Random _random;

  Duration delayFor(int attempt) {
    final base = initial.inMilliseconds * pow(factor, attempt);
    final capped = min(base.toDouble(), max.inMilliseconds.toDouble());
    final spread = capped * jitter;
    final withJitter = capped - spread + _random.nextDouble() * spread * 2;
    return Duration(milliseconds: withJitter.round().clamp(0, max.inMilliseconds));
  }
}
