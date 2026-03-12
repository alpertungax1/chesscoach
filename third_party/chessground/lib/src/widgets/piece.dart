import 'package:dartchess/dartchess.dart' show Piece, Role;
import 'package:flutter/widgets.dart';
import '../models.dart';
import '../images.dart';

/// Widget that displays a chess piece.
class PieceWidget extends StatelessWidget {
  const PieceWidget({
    super.key,
    required this.piece,
    required this.size,
    required this.pieceAssets,
    this.opacity,
    this.blindfoldMode = false,
    this.upsideDown = false,
  });

  /// Specifies the role and color of the piece.
  final Piece piece;

  /// Size of the board square the piece will occupy.
  final double size;

  /// Piece set assets.
  final PieceAssets pieceAssets;

  /// Pieces are hidden in blindfold mode.
  final bool blindfoldMode;

  /// If `true` the piece is displayed fliped on Y axis.
  final bool upsideDown;

  /// This value is used to animate the opacity of the piece.
  final Animation<double>? opacity;

  /// [AssetImage] provider for the piece.
  AssetImage get imageProvider => pieceAssets[piece.kind]!;

  Offset _pieceOffset(double size) {
    return switch (piece.role) {
      Role.pawn => Offset(size * -0.01, size * -0.07),
      Role.knight => Offset(size * -0.035, size * -0.095),
      Role.bishop => Offset(size * -0.02, size * -0.085),
      Role.rook => Offset(size * -0.015, size * -0.07),
      Role.queen => Offset(size * -0.018, size * -0.09),
      Role.king => Offset(size * -0.02, size * -0.1),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (blindfoldMode) {
      return SizedBox(width: size, height: size);
    }

    final fromCache = ChessgroundImages.instance.get(imageProvider);

    final image = fromCache != null
        ? RawImage(
            image: fromCache,
            debugImageLabel: 'PieceWidgetCache(${imageProvider.assetName})',
            width: size,
            height: size,
            opacity: opacity,
          )
        : Image(
            image: imageProvider,
            width: size,
            height: size,
            opacity: opacity,
          );

    final centeredImage = SizedBox(
      width: size,
      height: size,
      child: Transform.translate(
        offset: _pieceOffset(size),
        child: Center(
          child: upsideDown ? Transform.flip(flipY: true, child: image) : image,
        ),
      ),
    );

    return centeredImage;
  }
}
