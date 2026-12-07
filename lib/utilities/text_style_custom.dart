import 'package:flutter/cupertino.dart';
import 'package:nimiro/utilities/font_res.dart';

/// Nimiro's text styles.
///
/// The method names (`outFit*` / `unbounded*`) are historical call-site names
/// from the old Outfit/Unbounded design. Both now resolve to the Facebook-style
/// pair: Noto Sans for Latin and Noto Sans Arabic as the glyph fallback.
class TextStyleCustom {
  static TextStyle _style({
    required String fontFamily,
    required FontWeight fontWeight,
    Color? color,
    double? opacity,
    double fontSize = 14,
  }) =>
      TextStyle(
          color: color?.withValues(alpha: opacity ?? 1),
          // Latin glyphs use the requested Noto Sans weight; Arabic glyphs
          // fall back to the matching Noto Sans Arabic weight. Font size and
          // weight are identical in every locale, so mixed Arabic/Latin lines
          // stay balanced.
          fontSize: fontSize,
          fontFamily: fontFamily,
          fontWeight: fontWeight,
          fontFamilyFallback: FontRes.arabicFallback);

  static TextStyle outFitBlack900(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansBlack900,
          fontWeight: FontWeight.w900,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitExtraBold800(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansExtraBold800,
          fontWeight: FontWeight.w800,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitBold700(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansBold700,
          fontWeight: FontWeight.w700,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitSemiBold600(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansSemiBold600,
          fontWeight: FontWeight.w600,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitMedium500(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansMedium500,
          fontWeight: FontWeight.w500,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitRegular400(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansRegular400,
          fontWeight: FontWeight.w400,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitLight300(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansLight300,
          fontWeight: FontWeight.w300,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitExtraLight200(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansExtraLight200,
          fontWeight: FontWeight.w200,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle outFitThin100(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansThin100,
          fontWeight: FontWeight.w100,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedBlack900(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansBlack900,
          fontWeight: FontWeight.w900,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedBold700(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansBold700,
          fontWeight: FontWeight.w700,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedExtraBold800(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansExtraBold800,
          fontWeight: FontWeight.w800,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedExtraLight100(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansExtraLight200,
          fontWeight: FontWeight.w200,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedLight200(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansLight300,
          fontWeight: FontWeight.w300,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedMedium500(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansMedium500,
          fontWeight: FontWeight.w500,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedRegular400(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansRegular400,
          fontWeight: FontWeight.w400,
          color: color,
          opacity: opacity,
          fontSize: fontSize);

  static TextStyle unboundedSemiBold600(
          {Color? color, double? opacity, double fontSize = 14}) =>
      _style(
          fontFamily: FontRes.notoSansSemiBold600,
          fontWeight: FontWeight.w600,
          color: color,
          opacity: opacity,
          fontSize: fontSize);
}
