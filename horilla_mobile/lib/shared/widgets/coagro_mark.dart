import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// The Coagro Work mark: the house with the leaf, without the wordmark.
///
/// Rendered from the web app's `static/images/brand/coagro-work-icon.svg`
/// into `Assets/coagro-work-mark.png`, so the app needs no SVG dependency.
/// Kept as one widget so the next asset change is still one edit.
class CoagroMark extends StatelessWidget {
  const CoagroMark({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'Assets/coagro-work-mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'Coagro RH',
    );
  }
}

/// The full Coagro Work logo, as on the web sign-in screen.
class CoagroLockup extends StatelessWidget {
  const CoagroLockup({super.key, this.width = 150});

  final double width;

  @override
  Widget build(BuildContext context) {
    // Rendered from the web app's `horilla_theme/.../img/logo.svg` (790 x 545).
    return Image.asset(
      'Assets/coagro-work-logo.png',
      width: width,
      fit: BoxFit.contain,
      semanticLabel: 'Coagro RH',
    );
  }
}

/// The 40pt white tile holding the mark, used at the top of Home.
class CoagroMarkTile extends StatelessWidget {
  const CoagroMarkTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppShadows.floating,
      ),
      alignment: Alignment.center,
      child: const CoagroMark(size: 30),
    );
  }
}
