import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/data/opening/opening_book.dart';

void main() {
  test('en uzun prefix acilisi secer', () {
    const book = OpeningBook(
      <OpeningBookEntry>[
        OpeningBookEntry(
          eco: 'B20',
          name: 'Sicilian Defense',
          variation: 'Open',
          moves: <String>['e2e4', 'c7c5'],
        ),
        OpeningBookEntry(
          eco: 'B23',
          name: 'Sicilian Defense',
          variation: 'Closed',
          moves: <String>['e2e4', 'c7c5', 'b1c3'],
        ),
      ],
    );

    final match = book.match(<String>['e2e4', 'c7c5', 'b1c3']);
    expect(match, isNotNull);
    expect(match!.variation, 'Closed');
  });
}

