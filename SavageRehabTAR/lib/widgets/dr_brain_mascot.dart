import 'package:flutter/material.dart';

/// Visual mascot widget for the app.
///
/// This intentionally reuses existing Dr. Brain artwork under `assets/images/`.
/// Keep this as the single source of truth for which asset corresponds to which
/// mascot “role” (main / coach / educator).
enum DrBrainVariant {
  /// Neutral/default mascot.
  main,

  /// Encouragement / coaching moments.
  coachThumbsUp,
  coachClap,
  coachProud,
  coachExcited,

  /// Educational / explanatory moments.
  educatorTeaching,
  educatorReading,
  educatorThinking,
  educatorCurious,
  educatorMeasuring,

  /// Other specialized variants (use intentionally).
  concerned,
  happy,
  focused,
  sleeping,
  surprised,
  walking,
  running,
  biking,
  front,
  back,
  left,
  right,
  legacy1,
}

extension DrBrainVariantAsset on DrBrainVariant {
  String get assetPath {
    switch (this) {
      case DrBrainVariant.main:
        return 'assets/images/Dr._Brain_Main.png';
      case DrBrainVariant.coachThumbsUp:
        return 'assets/images/Dr._Brain_Thumbs_Up.png';
      case DrBrainVariant.coachClap:
        return 'assets/images/Dr._Brain_Clap.png';
      case DrBrainVariant.coachProud:
        return 'assets/images/Dr._Brain_Proud.png';
      case DrBrainVariant.coachExcited:
        return 'assets/images/Dr._Brain_Excited.png';
      case DrBrainVariant.educatorTeaching:
        return 'assets/images/Dr._Brain_Teaching.png';
      case DrBrainVariant.educatorReading:
        return 'assets/images/Dr._Brain_Reading.png';
      case DrBrainVariant.educatorThinking:
        return 'assets/images/Dr._Brain_Thinking.png';
      case DrBrainVariant.educatorCurious:
        return 'assets/images/Dr._Brain_Curious.png';
      case DrBrainVariant.educatorMeasuring:
        return 'assets/images/Dr._Brain_Measuring.png';
      case DrBrainVariant.concerned:
        return 'assets/images/Dr._Brain_Concerned.png';
      case DrBrainVariant.happy:
        return 'assets/images/Dr._Brain_Happy.png';
      case DrBrainVariant.focused:
        return 'assets/images/Dr._Brain_Focused.png';
      case DrBrainVariant.sleeping:
        return 'assets/images/Dr._Brain_Sleeping.png';
      case DrBrainVariant.surprised:
        return 'assets/images/Dr._Brain_Suprised.png';
      case DrBrainVariant.walking:
        return 'assets/images/Dr._Brain_Walking.png';
      case DrBrainVariant.running:
        return 'assets/images/Dr._Brain_Running.png';
      case DrBrainVariant.biking:
        return 'assets/images/Dr._Brain_Biking.png';
      case DrBrainVariant.front:
        return 'assets/images/Dr._Brain_Front.png';
      case DrBrainVariant.back:
        return 'assets/images/Dr._Brain_Back.png';
      case DrBrainVariant.left:
        return 'assets/images/Dr._Brain_Left.png';
      case DrBrainVariant.right:
        return 'assets/images/Dr._Brain_Right.png';
      case DrBrainVariant.legacy1:
        return 'assets/images/Dr._Brain_1.png';
    }
  }
}

/// Renders a Dr. Brain variant at a given square `size` without distortion.
///
/// - No default animation (keeps the mascot calm during active exercises).
/// - Uses `BoxFit.contain` to preserve aspect ratio.
class DrBrainMascot extends StatelessWidget {
  const DrBrainMascot({super.key, required this.variant, required this.size, this.semanticsLabel});

  final DrBrainVariant variant;
  final double size;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 16, offset: const Offset(0, 10)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.22),
          child: Image.asset(
            variant.assetPath,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            semanticLabel: semanticsLabel,
          ),
        ),
      ),
    );
  }
}
