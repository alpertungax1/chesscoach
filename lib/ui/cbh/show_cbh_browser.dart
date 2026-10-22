import 'package:flutter/widgets.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_fluent.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_material.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_outcome.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';

Future<CbhBrowserOutcome> showCbhBrowser(BuildContext context) {
  if (isMobilePlatform) {
    return showMaterialCbhBrowser(context);
  }
  return showFluentCbhBrowser(context);
}

/// Picks a PGN, CBH or CBV file. Large ChessBase databases open the browser
/// instead of being copied into the library.
Future<CbhBrowserOutcome?> importChessFile(
  BuildContext context,
  AnalysisController controller,
) async {
  await controller.pickAndImportPgn();
  if (!context.mounted || !controller.hasCbhBrowser) {
    return null;
  }
  return showCbhBrowser(context);
}
