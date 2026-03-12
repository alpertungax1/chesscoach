import 'dart:ui' as ui;

import 'package:dartchess/dartchess.dart' show Piece;
import 'package:flutter/widgets.dart';
import '../models.dart';
import '../images.dart';

/// Widget that displays a chess piece.
class PieceWidget extends StatefulWidget {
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

  @override
  State<PieceWidget> createState() => _PieceWidgetState();
}

class _PieceWidgetState extends State<PieceWidget> {
  ui.Image? _image;

  AssetImage get _imageProvider => widget.imageProvider;

  @override
  void initState() {
    super.initState();
    _ensureLoaded();
  }

  @override
  void didUpdateWidget(covariant PieceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageProvider != widget.imageProvider) {
      _image = null;
      _ensureLoaded();
    }
  }

  Future<void> _ensureLoaded() async {
    final image = await ChessgroundImages.instance.load(
      _imageProvider,
      devicePixelRatio:
          WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _image = image;
    });
  }

  Offset _logicalOffset(ui.Image image) {
    final opaqueBounds = ChessgroundImages.instance.getOpaqueBounds(_imageProvider);
    if (opaqueBounds == null) {
      return Offset.zero;
    }

    final imageCenter = Offset((image.width - 1) / 2, (image.height - 1) / 2);
    final opaqueCenter = opaqueBounds.center;
    final scale = widget.size / image.width;
    return Offset(
      (imageCenter.dx - opaqueCenter.dx) * scale,
      (imageCenter.dy - opaqueCenter.dy) * scale,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.blindfoldMode) {
      return SizedBox(width: widget.size, height: widget.size);
    }

    final image = _image;
    if (image == null) {
      return SizedBox(width: widget.size, height: widget.size);
    }

    final piece = RawImage(
      image: image,
      debugImageLabel: 'PieceWidgetCache(${_imageProvider.assetName})',
      width: widget.size,
      height: widget.size,
      opacity: widget.opacity,
    );

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Transform.translate(
        offset: _logicalOffset(image),
        child: Center(
          child: widget.upsideDown ? Transform.flip(flipY: true, child: piece) : piece,
        ),
      ),
    );
  }
}
