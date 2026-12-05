import 'package:flutter_test/flutter_test.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/languages/local_translations.dart';

void main() {
  final en = LocalTranslations.maps['en']!;
  final ar = LocalTranslations.maps['ar']!;

  test('English and Arabic maps contain exactly the same keys', () {
    expect(en.keys.toSet(), ar.keys.toSet());
  });

  test('multi-line keys use real newlines, not literal backslash-n', () {
    for (final map in [en, ar]) {
      for (final entry in map.entries) {
        expect(entry.key.contains(r'\n'), isFalse,
            reason: 'key contains a literal \\n: ${entry.key}');
        expect(entry.value.contains(r'\n'), isFalse,
            reason: 'value contains a literal \\n: ${entry.value}');
      }
    }
  });

  test('previously missing LKey values exist in both languages', () {
    final keys = [
      LKey.emailIsNotValid,
      LKey.noPost,
      LKey.shareProfile,
      LKey.theHostHasTurnedOffYourVideo,
      LKey.theHostHasTurnedOffYourAudio,
      LKey.theCoHostHasTurnedOffTheirVideo,
      LKey.theCoHostHasTurnedOffTheirAudio,
      LKey.yourProfileIsAlreadyInUseForDummyEtc,
    ];
    for (final key in keys) {
      expect(en.containsKey(key), isTrue, reason: 'missing from en: $key');
      expect(ar.containsKey(key), isTrue, reason: 'missing from ar: $key');
    }
  });

  test('settings subtitles and UI messages are translated', () {
    final keys = [
      LKey.coinWalletSubtitle,
      LKey.savedPostsSubtitle,
      LKey.blockedUsersSubtitle,
      LKey.languagesSubtitle,
      LKey.whoCanSeePostsSubtitle,
      LKey.showMyFollowingsSubtitle,
      LKey.showChatBtnSubtitle,
      LKey.notificationsSubtitle,
      LKey.termsOfUseSubtitle,
      LKey.privacyPolicySubtitle,
      LKey.logOutSubtitle,
      LKey.deleteAccountSubtitle,
      LKey.failedToCopyToClipboard,
      LKey.postNotFound,
      LKey.invalidContent,
      LKey.videoNotFound,
      LKey.audioExtractionFailed,
      LKey.noImagesToUpload,
      LKey.colorFilterFailed,
      LKey.appleSignInCouldNotComplete,
      LKey.genericErrorTryAgain,
      LKey.imageSavedSuccessfully,
      LKey.urlNotFound,
      LKey.captureFileNotFound,
      LKey.joinRoomFailed,
      LKey.localViewNotFound,
      LKey.noOneCanLive,
      LKey.noUsersInLivestream,
      LKey.supportWelcomeMessage,
      LKey.sharedAPhoto,
      LKey.sharedAVideo,
      LKey.sharedAPost,
      LKey.sentAVoiceMessage,
      LKey.sentAGift,
      LKey.sentAGIF,
      LKey.sentAStoryReply,
      LKey.chatYouPrefix,
      LKey.chatYouSentPrefix,
      LKey.chatSentYouPrefix,
      LKey.chatAnImage,
      LKey.chatAVideo,
      LKey.chatAGift,
      LKey.chatAVoiceMessage,
      LKey.chatAGIF,
      LKey.chatAStoryReply,
      LKey.chatPostMessage,
      LKey.chatPostMessageReceived,
      LKey.noCoinPackagesYet,
      LKey.coinPackageNotLinked,
      LKey.liveStreamsUnavailable,
      LKey.unableToLoadLiveStreams,
      LKey.uploadFailed,
      LKey.postFailed,
      LKey.instagramNotInstalled,
      LKey.cannotMessageBlocked,
      LKey.unknownArtist,
      LKey.liveSignCheckFailed,
      LKey.none,
      LKey.align,
    ];
    for (final key in keys) {
      expect(en.containsKey(key), isTrue, reason: 'missing from en: $key');
      expect(ar.containsKey(key), isTrue, reason: 'missing from ar: $key');
      expect(ar[key], isNot(key),
          reason: 'Arabic value is still English: $key');
    }
  });

  test('camera colour-filter names are translated', () {
    const filters = [
      'Normal',
      'Vintage',
      'Warm',
      'Cool',
      'Grayscale',
      'Low Saturation',
      'Night Vision',
      'Vintage Purple',
      'Cool Tone',
      'Warm Tone',
      'Shadow Boost',
      'Faded',
      'Green Boost',
    ];
    for (final key in filters) {
      expect(en.containsKey(key), isTrue, reason: 'missing from en: $key');
      expect(ar.containsKey(key), isTrue, reason: 'missing from ar: $key');
      expect(ar[key], isNot(key),
          reason: 'Arabic value is still English: $key');
    }
  });
}
