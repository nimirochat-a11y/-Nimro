import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nimiro/common/widget/theme_blur_bg.dart';
import 'package:nimiro/screen/splash_screen/splash_screen_controller.dart';
import 'package:nimiro/utilities/asset_res.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    Get.put(SplashScreenController());
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050B1A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ThemeBlurBg(),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Center(
              child: Transform.scale(
                scale: 1.0 + (_controller.value * .025),
                child: Image.asset(
                  AssetRes.nimiroLogo,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          // Loading bar pinned to the bottom while the app finishes
          // loading; it disappears automatically on navigation.
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: Color(0x1AFFFFFF),
                    color: Color(0xFF3D8BFF),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
