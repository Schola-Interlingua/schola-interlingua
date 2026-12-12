import 'dart:math';

/// Read only the sampled elements, even when the source is the whole dictionary.
/// Simulate the end of a Fisher–Yates shuffle using the changed positions.
List<T> sampleWithoutReplacement<T>(List<T> source, int count, Random random) {
  final swapped = <int, int>{};
  final result = <T>[];
  for (
    var remaining = source.length;
    remaining > 0 && result.length < count;
    remaining--
  ) {
    final pick = random.nextInt(remaining);
    result.add(source[swapped[pick] ?? pick]);
    final last = remaining - 1;
    swapped[pick] = swapped[last] ?? last;
  }
  return result;
}
