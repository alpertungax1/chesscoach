import 'package:dartchess/dartchess.dart' show Piece, PieceKind;
import 'package:flutter/widgets.dart';
import '../models.dart';
import '../images.dart';

/// Widget that displays a chess piece.
class PieceWidget extends StatelessWidget {
  static const double _referenceAssetSize = 128.0;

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
    final referenceOffset = switch (piece.kind) {
      PieceKind.blackBishop => const Offset(0.044, -9.655),
      PieceKind.blackKing => const Offset(0.553, -9.07),
      PieceKind.blackKnight => const Offset(-4.138, -5.108),
      PieceKind.blackPawn => const Offset(0.004, -9.678),
      PieceKind.blackQueen => const Offset(0.076, -4.206),
      PieceKind.blackRook => const Offset(-0.001, -1.158),
      PieceKind.whiteBishop => const Offset(0.044, -9.655),
      PieceKind.whiteKing => const Offset(0.553, -9.07),
      PieceKind.whiteKnight => const Offset(-4.138, -5.108),
      PieceKind.whitePawn => const Offset(0.004, -9.678),
      PieceKind.whiteQueen => const Offset(0.132, -5.925),
      PieceKind.whiteRook => const Offset(-0.001, -1.106),
    };
    return Offset(
      size * (referenceOffset.dx / _referenceAssetSize),
      size * (referenceOffset.dy / _referenceAssetSize),
    );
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
