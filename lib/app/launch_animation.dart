import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:lottie/lottie.dart';

/// Null if it cannot be read: the app then opens without it.
Future<LottieComposition?> loadLaunchAnimation() async {
  try {
    return await AssetLottie('assets/animations/launch.json').load();
  } catch (_) {
    return null;
  }
}

/// The logo, for 0.8 seconds or until touched. It starts on the exact picture
/// Android shows while the app loads, so there is no visible jump.
class LaunchAnimation extends StatefulWidget {
  const LaunchAnimation(
    this.composition, {
    super.key,
    required this.leaving,
    required this.onPlayed,
    required this.onGone,
  });
  final LottieComposition composition;

  /// The app is ready below: fade out and let touches through.
  final bool leaving;
  final VoidCallback onPlayed;
  final VoidCallback onGone;

  @override
  State<LaunchAnimation> createState() => _LaunchAnimationState();
}

class _LaunchAnimationState extends State<LaunchAnimation>
    with SingleTickerProviderStateMixin {
  // Flutter shortens it by itself when the phone asks for fewer animations.
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.composition.duration,
  );

  @override
  void initState() {
    super.initState();
    _play();
  }

  Future<void> _play() async {
    // Before the first picture is really on screen, nobody would see it. The
    // limit makes sure the app always opens.
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized.timeout(
      const Duration(seconds: 1),
      onTimeout: () {},
    );
    if (mounted) _controller.forward().whenComplete(widget.onPlayed);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: widget.leaving,
    child: AnimatedOpacity(
      opacity: widget.leaving ? 0 : 1,
      duration: const Duration(milliseconds: 150),
      onEnd: widget.onGone,
      child: Listener(
        onPointerDown: (_) => widget.onPlayed(),
        child: AnnotatedRegion(
          value: SystemUiOverlayStyle.dark, // clock and battery in black
          child: ColoredBox(
            color: Colors.white,
            child: Center(
              child: ExcludeSemantics(
                child: Lottie(
                  composition: widget.composition,
                  controller: _controller,
                  width:
                      240, // the size Android uses for the icon while loading
                  height: 240,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
