import 'package:chesscoach/util/text_encoding_utils.dart';

void main() {
  const samples = <String>[
    'Ece Byk',
    'Ece B?y?k??',
    'Ece Bıyıkçı',
    'Efe Gngr',
    'zkan Uur',
  ];
  for (final sample in samples) {
    // ignore: avoid_print
    print('$sample => ${repairChessText(sample)}');
  }
}
