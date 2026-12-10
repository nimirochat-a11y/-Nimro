import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nimiro/screen/splash_screen/splash_screen_controller.dart';

/// Invisible startup screen: a plain dark frame while the app loads, then
/// it hands over to the next screen (language/login/dashboard) as soon as
/// the controller finishes. No logo, no progress bar.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Get.put(SplashScreenController());
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF050B1A),
      body: SizedBox.shrink(),
    );
  }
}
