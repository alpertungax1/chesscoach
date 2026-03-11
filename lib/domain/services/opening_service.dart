import 'package:chesscoach/data/opening/opening_book.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class OpeningService {
  const OpeningService(this._book);

  final OpeningBook _book;

  OpeningMatch? detect(List<String> moves) => _book.match(moves);
}
