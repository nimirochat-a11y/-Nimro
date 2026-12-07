import 'package:flutter/cupertino.dart';
import 'package:nimiro/utilities/font_res.dart';
import 'package:get/get.dart';

class TextStyleCustom {
  static double _scale(double size) {
    final lang = Get.locale?.languageCode ?? 'ar';
    return lang == 'ar' ? size : size * 0.86;
  }

  static TextStyle _style({
    required String fontFamily,
    required FontWeight fontWeight,
    Color? color,
    double? opacity,
    double fontSize = 14,
  }) {
    final isArabic = (Get.locale?.languageCode ?? 'ar') == 'ar';
    return TextStyle(
        color: color?.withValues(alpha: opacity ?? 1),
        fontSize: _scale(fontSize),
        // Arabic UI uses Cairo for both scripts so English words in Arabic
        // sentences keep the same family, weight and optical size.
        fontFamily: isArabic ? FontRes.cairo : fontFamily,
        fontWeight: fontWeight,
        fontFamilyFallback: FontRes.arabicFallback);
  }

  static TextStyle outFitBlack900(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitBlack900,
          fontWeight: FontWeight.w900,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitExtraBold800(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitExtraBold800,
          fontWeight: FontWeight.w800,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitBold700(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitBold700,
          fontWeight: FontWeight.w700,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitSemiBold600(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitSemiBold600,
          fontWeight: FontWeight.w600,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitMedium500(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitMedium500,
          fontWeight: FontWeight.w500,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitRegular400(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitRegular400,
          fontWeight: FontWeight.w400,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitLight300(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitLight300,
          fontWeight: FontWeight.w300,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitExtraLight200(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitExtraLight200,
          fontWeight: FontWeight.w200,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitThin100(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.outFitThin100,
          fontWeight: FontWeight.w100,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedBlack900(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedBlack900,
          fontWeight: FontWeight.w900,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedBold700(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedBold700,
          fontWeight: FontWeight.w700,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedExtraBold800(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedExtraBold800,
          fontWeight: FontWeight.w800,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedExtraLight100(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedExtraLight100,
          fontWeight: FontWeight.w200,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedLight200(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedLight200,
          fontWeight: FontWeight.w300,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedMedium500(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedMedium500,
          fontWeight: FontWeight.w500,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedRegular400(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedRegular400,
          fontWeight: FontWeight.w400,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedSemiBold600(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.unboundedSemiBold600,
          fontWeight: FontWeight.w600,
          color: color,
          opacity: opacity,
          fontSize: fontSize);
}
