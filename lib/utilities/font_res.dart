class FontRes {
  /// Facebook-style type pair: Noto Sans covers Latin and Noto Sans Arabic
  /// covers Arabic, matching the fonts Facebook uses on Android. The pair is
  /// declared for every weight, so mixed Arabic/Latin lines keep the same
  /// size and weight in all locales.
  static const String notoSansArabic = 'NotoSansArabic';

  /// Arabic-capable fallback used whenever a glyph is missing from the Latin
  /// Noto Sans families.
  static const List<String> arabicFallback = <String>[notoSansArabic];

  static const String notoSansBlack900 = 'NotoSansBlack';
  static const String notoSansExtraBold800 = 'NotoSansExtraBold';
  static const String notoSansBold700 = 'NotoSansBold';
  static const String notoSansSemiBold600 = 'NotoSansSemiBold';
  static const String notoSansMedium500 = 'NotoSansMedium';
  static const String notoSansRegular400 = 'NotoSansRegular';
  static const String notoSansLight300 = 'NotoSansLight';
  static const String notoSansExtraLight200 = 'NotoSansExtraLight';
  static const String notoSansThin100 = 'NotoSansThin';
}
