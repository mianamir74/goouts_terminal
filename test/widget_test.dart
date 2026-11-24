// Placeholder test.
//
// `flutter create` generates a counter smoke test referencing MyApp. This app
// has no MyApp and no counter, so that test could never compile. Replaced
// rather than deleted, so `flutter test` has something valid to run and the
// file is an obvious place to put the first real test.
//
// FIRST REAL TESTS TO WRITE HERE, in order of value:
//   1. The evidence pack is append only. Prove an update is rejected.
//   2. Betterment maths, against the worked examples in
//      goouts/research/short_stay_dispute_resolution.md
//   3. A concurrent double booking is refused by the transaction.
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('project builds and tests run', () {
    expect(1 + 1, 2);
  });
}
