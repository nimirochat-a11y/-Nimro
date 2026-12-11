import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:detectable_text_field/detectable_text_field.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:retrytech_plugin/retrytech_plugin.dart';
import 'package:nimiro/common/controller/base_controller.dart';
import 'package:nimiro/common/controller/restriction_guard.dart';
import 'package:nimiro/common/extensions/common_extension.dart';
import 'package:nimiro/common/extensions/string_extension.dart';
import 'package:nimiro/common/functions/media_picker_helper.dart';
import 'package:nimiro/common/manager/firebase_notification_manager.dart';
import 'package:nimiro/common/manager/logger.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/service/api/add_post_story_service.dart';
import 'package:nimiro/common/service/upload/upload_queue_service.dart';
import 'package:nimiro/common/service/utils/web_service.dart';
import 'package:nimiro/common/service/api/common_service.dart';
import 'package:nimiro/common/service/sight_engin/sight_engine_service.dart';
import 'package:nimiro/common/service/utils/params.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/general/location_place_model.dart';
import 'package:nimiro/model/general/place_detail.dart';
import 'package:nimiro/model/general/settings_model.dart';
import 'package:nimiro/model/post_story/post_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/camera_screen/camera_screen.dart';
import 'package:nimiro/screen/camera_screen/camera_screen_controller.dart';
import 'package:nimiro/screen/color_filter_screen/widget/color_filtered.dart';
import 'package:nimiro/screen/comment_sheet/helper/comment_helper.dart';
import 'package:nimiro/screen/create_feed_screen/create_feed_screen.dart';
import 'package:nimiro/screen/dashboard_screen/dashboard_screen_controller.dart';
import 'package:nimiro/screen/profile_screen/profile_screen_controller.dart';
import 'package:nimiro/screen/selected_music_sheet/selected_music_sheet_controller.dart';
import 'package:nimiro/utilities/app_res.dart';
import 'package:nimiro/utilities/asset_res.dart';
import 'package:video_player/video_player.dart';

enum DetectType { hashTag, atSign }

class CreateFeedScreenController extends BaseController {
  final dashboardController = Get.find<DashboardScreenController>();
  Rx<FeedPostType> feedPostType = FeedPostType.text.obs;
  RxBool canComment = true.obs;
  final RetrytechPlugin _retrytechPlugin = RetrytechPlugin();

  CommentHelper commentHelper = CommentHelper();
  User? myUser = SessionManager.instance.getUser();
  RxList<ImageWithFilter> images = <ImageWithFilter>[].obs;
  List<num> mentionUserIds = [];

  Rx<ImageWithFilter?> video = Rx(null);
  Rx<Places?> selectedLocation = Rx(null);
  RxDouble progress = 0.0.obs;
  // Guards the publish button: set immediately on tap so the UI can show a
  // spinner and repeated taps cannot start duplicate uploads.
  RxBool isPublishing = false.obs;
  Rx<VideoPlayerController?> videoPlayerController = Rx(null);
  RxInt selectedImageIndex = 0.obs;
  Function({Post? post, CreateFeedType? type})? onAddPost;
  CreateFeedType createType;
  Rx<PostStoryContent?> content;

  Rx<Setting?> setting = Rx(null);

  CreateFeedScreenController(this.onAddPost, this.createType, this.content);

  UploadType _lastUploadType = UploadType.none;

  // High-accuracy fix taken while the screen is open. Reusing a fresh fix
  // keeps "Publish" instant without falling back to a rough location.
  Position? _cachedPosition;
  DateTime? _cachedPositionAt;

  String localPath = '';

  @override
  Future<void> onInit() async {
    localPath = await PlatformPathExtension.localPath;
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    Future.wait({_fetchSetting()});
    // Warm up the GPS while the author is writing the caption, so the exact
    // fix is ready the moment they tap Publish.
    unawaited(_prefetchLocation());
  }

  @override
  void onClose() {
    super.onClose();
    videoPlayerController.value?.dispose();
  }

  Future _fetchSetting() async {
    setting.value = SessionManager.instance.getSettings();
    bool result = await CommonService.instance.fetchGlobalSettings();
    if (result == true) {
      setting.value = SessionManager.instance.getSettings();
    }
  }

  void handleUpload() async {
    // Ignore taps while a publish is already in flight (GPS lookup,
    // moderation or upload). Without this guard a slow location fix made the
    // button look dead and every extra tap started another upload.
    if (isPublishing.value || BaseController.share.isLoading.value) return;

    FocusManager.instance.primaryFocus?.unfocus();

    // Early return if nothing to upload for feed posts
    if (_shouldAbortUpload()) {
      Loggers.warning('Nothing to upload. Aborting...');
      return;
    }

    isPublishing.value = true;
    try {
      final rawDescription = commentHelper.detectableTextController.text;

      final postParams = await _buildPostParams(rawDescription);

      Loggers.info('Post Data: $postParams');

      if (createType == CreateFeedType.reel) {
        await _uploadPostHandler(postParams);
      } else {
        // Moderation shows its own global loader, so the button spinner can
        // stop as soon as we hand the post over to it.
        isPublishing.value = false;
        runContentModerationAndUpload(
          description: rawDescription,
          params: postParams,
        );
      }
    } catch (e) {
      Loggers.error('handleUpload failed: $e');
      BaseController.share.showSnackBar(LKey.uploadingFailed.tr);
    } finally {
      isPublishing.value = false;
    }
  }

  bool _shouldAbortUpload() {
    return createType == CreateFeedType.feed &&
        images.isEmpty &&
        video.value == null &&
        commentHelper.detectableTextController.text.isEmpty;
  }

  Future<Map<String, dynamic>> _buildPostParams(String rawDescription) async {
    final params = <String, dynamic>{
      if (rawDescription.isNotEmpty) Params.description: rawDescription,
      Params.canComment: canComment.value ? 1 : 0,
    };

    _addTextDetections(params, rawDescription);
    _addLocationData(params);

    if (selectedLocation.value == null) {
      if (createType == CreateFeedType.reel) {
        await _addCurrentLocationData(params);
      } else {
        // Feed posts without a picked place still get a fresh GPS fix for
        // the distance maths; only the exact pair is sent, so the public
        // location stays private/rounded on the server.
        await _addExactCurrentLocationData(params);
      }
    }

    return params;
  }

  void _addTextDetections(Map<String, dynamic> params, String rawDescription) {
    final mentionUsernames = _extractUniqueMentions(rawDescription);
    final hashtags = _extractUniqueHashtags(rawDescription);
    final processedDescription =
        _processMentions(rawDescription, mentionUsernames);

    if (processedDescription != rawDescription) {
      params[Params.description] = processedDescription;
    }

    if (hashtags.isNotEmpty) {
      params[Params.hashtags] = hashtags.join(',');
    }

    if (mentionUserIds.isNotEmpty) {
      params[Params.mentionedUserIds] = mentionUserIds.join(',');
    }
  }

  List<String> _extractUniqueMentions(String text) {
    return TextPatternDetector.extractDetections(text, atSignRegExp)
        .where((text) => text.contains('@'))
        .map((text) => text.replaceAll('@', ''))
        .toSet()
        .toList();
  }

  List<String> _extractUniqueHashtags(String text) {
    return TextPatternDetector.extractDetections(text, hashTagRegExp)
        .where((text) => text.contains('#'))
        .map((text) => text.replaceAll('#', ''))
        .toSet()
        .toList();
  }

  String _processMentions(String text, List<String> mentionUsernames) {
    var processedText = text;

    for (final username in mentionUsernames) {
      final user = commentHelper.allMentionUsers
          .firstWhereOrNull((u) => u.username == username);
      if (user != null && user.id != null) {
        processedText = processedText.replaceAllMapped(
          RegExp(RegExp.escape('@$username')),
          (_) => '@${user.id}',
        );
        mentionUserIds.addIf(!mentionUserIds.contains(user.id), user.id!);
      }
    }

    return processedText;
  }

  void _addLocationData(Map<String, dynamic> params) {
    final location = selectedLocation.value;
    if (location == null) return;

    final lat = location.location?.latitude;
    final lon = location.location?.longitude;

    params.addAll({
      Params.country: location.shortCountry,
      Params.state: location.shortState,
      Params.placeTitle: location.placeTitle,
      if (lat != null) Params.placeLat: '$lat',
      if (lon != null) Params.placeLon: '$lon',
      // A place picked from the search sheet is a real, precise coordinate.
      if (lat != null) Params.placeLatExact: '$lat',
      if (lon != null) Params.placeLonExact: '$lon',
    });
  }

  /// A recent high-accuracy fix from the screen's warm-up, or a fresh one
  /// when it is older than two minutes. Never prompts for permission.
  Future<Position?> _getBestPosition() async {
    final cached = _cachedPosition;
    final cachedAt = _cachedPositionAt;
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt).inSeconds < 120) {
      return cached;
    }

    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return cached;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _cachedPosition = position;
      _cachedPositionAt = DateTime.now();
      return position;
    } catch (e) {
      Loggers.error('_getBestPosition $e');
      return cached;
    }
  }

  Future<void> _prefetchLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _cachedPosition = position;
      _cachedPositionAt = DateTime.now();
    } catch (e) {
      Loggers.error('_prefetchLocation $e');
    }
  }

  Future<void> _addCurrentLocationData(Map<String, dynamic> params) async {
    Position? position;
    PlaceDetail? detail;

    position = await _getBestPosition();

    // Only fall back to IP geolocation when GPS did not return a fix; this
    // avoids an extra network round-trip before the upload starts.
    if (position == null) {
      try {
        detail = await CommonService.instance.getIPPlaceDetail();
      } catch (e) {
        Loggers.error('_addCurrentLocationData ip $e');
      }
    }

    if (detail != null && detail.status == 'success') {
      if (detail.country != null) params[Params.country] = detail.country;
      if (detail.region != null) params[Params.state] = detail.region;
    }

    if (position != null) {
      // Full GPS precision, sent as the exact pair so Nearby distances are
      // real metres. The public pair stays the same here: the author chose
      // to attach the current location to this post.
      params.addAll({
        Params.placeLat: '${position.latitude}',
        Params.placeLon: '${position.longitude}',
        Params.placeLatExact: '${position.latitude}',
        Params.placeLonExact: '${position.longitude}',
      });
    } else if (detail != null && detail.status == 'success') {
      // IP geolocation is city-level. Keep it as the public place only, so
      // the API marks the distance as approximate instead of pretending.
      params.addAll({
        Params.placeLat: '${detail.lat}',
        Params.placeLon: '${detail.lon}',
      });
    }
  }

  Future<void> _addExactCurrentLocationData(Map<String, dynamic> params) async {
    try {
      // Never trigger a permission prompt just because someone is posting.
      // If location was already granted, attach a fresh exact fix; otherwise
      // the backend falls back to the user's last known location.
      final position = await _getBestPosition();
      if (position == null) return;
      params.addAll({
        Params.placeLatExact: '${position.latitude}',
        Params.placeLonExact: '${position.longitude}',
      });
    } catch (e) {
      // No GPS fix: the backend falls back to the user's last known
      // location, which is still better than dropping the post.
      Loggers.error('_addExactCurrentLocationData $e');
    }
  }

  void runContentModerationAndUpload(
      {required String description, required Map<String, dynamic> params}) {
    switch (feedPostType.value) {
      case FeedPostType.image:
        Loggers.info('Running SightEngine image moderation...');
        List<XFile> imageFiles = images.map((img) => img.media).toList();
        SightEngineService.shared.checkImagesInSightEngine(
          xFiles: imageFiles,
          completion: () {
            _uploadPostHandler(params);
          },
        );
        break;
      case FeedPostType.text:
        Loggers.info('Running SightEngine text moderation...');
        SightEngineService.shared.chooseTextModeration(
          text: description,
          completion: () {
            _uploadPostHandler(params);
          },
        );
        break;
      case FeedPostType.video:
        Loggers.info('Running SightEngine video moderation...');
        SightEngineService.shared.checkVideoInSightEngine(
          xFile: video.value!.media,
          duration: videoPlayerController.value?.value.duration.inSeconds ?? 0,
          completion: () {
            _uploadPostHandler(params);
          },
        );
        break;
    }
  }

  Future<void> _uploadPostHandler(Map<String, dynamic> postParams) async {
    // Restricted accounts: refuse before any upload starts.
    if (RestrictionGuard.blockIfRestricted()) return;

    // Close any previous screens if needed
    Get.back();
    if (createType == CreateFeedType.reel) {
      Get.back();
      Get.back();
    }
    Loggers.info('Post upload initiated...');

    PostModel? postResponse;
    _lastUploadType = UploadType.uploading;
    updateUploadingProgress(progress: 0);

    await Future.delayed(const Duration(milliseconds: 150));

    try {
      // Handle post upload based on post type
      switch (createType) {
        case CreateFeedType.reel:
          Loggers.info('Uploading Reel...');
          postResponse = await _handleReelUpload(content.value, postParams);
          break;

        case CreateFeedType.feed:
          switch (feedPostType.value) {
            case FeedPostType.image:
              Loggers.info('Uploading Image post...');
              postResponse = await _handleImageUpload(postParams);
              break;
            case FeedPostType.text:
              Loggers.info('Uploading Text post...');

              updateUploadingProgress(progress: 90);
              if (commentHelper.metaData.value != null) {
                postParams[Params.metadata] =
                    jsonEncode(commentHelper.metaData.value);
              }
              postResponse = await AddPostStoryService.instance
                  .addPostFeedText(param: postParams);
              break;
            case FeedPostType.video:
              Loggers.info('Uploading Video post...');
              postResponse = await _handleVideoUpload(postParams);
              break;
          }
      }

      // Check result and update progress
      if (postResponse?.status == true) {
        Post? post = postResponse?.data;
        if (post == null) {
          failedResponseSnackBar(message: LKey.postNotFound.tr);
          return;
        }
        Loggers.success('Post uploaded successfully ✅');

        // Notify profile controller if available
        if (Get.isRegistered<ProfileScreenController>(
            tag: ProfileScreenController.tag)) {
          final profileController = Get.find<ProfileScreenController>(
              tag: ProfileScreenController.tag);
          profileController.onAddPost(post: post, type: createType);
        }
        Loggers.info('''
                Post ID: ${post.id}
                Mention User IDs: ${post.mentionedUsers?.map((e) => e.id).toList()} 
              ''');
        _notifyMentionedUsers(post);
        _lastUploadType = UploadType.finish;
        updateUploadingProgress(progress: 100);
      } else {
        Loggers.error('Post upload failed ❌: ${postResponse?.message}');

        failedResponseSnackBar(message: postResponse?.message);
      }
    } catch (e, stacktrace) {
      Loggers.error('Exception during post upload: $e');
      Loggers.error(stacktrace.toString());
      failedResponseSnackBar(message: '$e');
    }
  }

  Future<void> _notifyMentionedUsers(Post post) async {
    const int batchSize = 5;
    List<Future> batch = [];

    for (final mentionUser in (post.mentionedUsers ?? [])) {
      if (mentionUser.notifyMention == 1 && mentionUser.id != myUser?.id) {
        batch.add(
            FirebaseNotificationManager.instance.sendLocalisationNotification(
          LKey.notifyMentionedInPost,
          type: NotificationType.post,
          body: NotificationInfo(id: post.id),
          deviceType: mentionUser.device,
          toUserId: mentionUser.id?.toString(),
          languageCode: mentionUser.appLanguage,
        ));

        if (batch.length >= batchSize) {
          await Future.wait(batch);
          batch.clear();
        }
      }
    }

    if (batch.isNotEmpty) {
      await Future.wait(batch);
    }
  }

  Future<PostModel?> _handleReelUpload(
      PostStoryContent? content, Map<String, dynamic> params) async {
    if (content == null) {
      return failedResponseSnackBar(message: LKey.invalidContent.tr);
    }

    final String videoPath = content.content ?? '';
    final String extractAudioPath = '${localPath}extract_audio.m4a';
    if (videoPath.isEmpty) {
      return failedResponseSnackBar(message: LKey.videoNotFound.tr);
    }
    SelectedMusic? selectedMusic = content.sound;
    bool hasAudio = content.hasAudio;
    Map<String, dynamic>? musicStep;

    if (hasAudio) {
      if (selectedMusic == null) {
        final duration = Duration(seconds: content.duration ?? 0);

        final String artistName = myUser?.username ?? LKey.unknownArtist.tr;

        Loggers.info('Extracting audio from video...');
        bool? success = await _retrytechPlugin.extractAudio(
            inputPath: videoPath, outputPath: extractAudioPath);

        if (success == false) {
          deleteFiles([videoPath, extractAudioPath]);
          return failedResponseSnackBar(message: LKey.audioExtractionFailed.tr);
        }

        Loggers.success('Audio extracted at: $extractAudioPath');

        // Load profile image or fallback to thumbnail
        final XFile? profileImage =
            await _loadProfileOrThumbnailImage(content.thumbNail);

        Loggers.info('Queueing extracted music upload...');
        musicStep = {
          'kind': 'multipart',
          'url': WebService.post.addUserMusic,
          'fields': {
            Params.title: AppRes.addMusicName,
            Params.duration: '${duration.inMinutes}:${duration.inSeconds % 60}',
            Params.artist: artistName,
          },
          'files': [
            {'field': Params.sound, 'path': extractAudioPath},
            if (profileImage != null)
              {'field': Params.image, 'path': profileImage.path},
          ],
        };
      } else {
        params[Params.soundID] = selectedMusic.music?.id;
      }
    }

    // Run every upload through the background queue so closing the app does
    // not cancel the reel.
    updateUploadingProgress(progress: 10);

    final steps = <Map<String, dynamic>>[
      if (musicStep != null) musicStep,
      {
        'kind': 'multipart',
        'url': WebService.setting.uploadFileGivePath,
        'fields': {},
        'files': [
          {'field': Params.file, 'path': videoPath},
        ],
      },
      {
        'kind': 'multipart',
        'url': WebService.setting.uploadFileGivePath,
        'fields': {},
        'files': [
          {'field': Params.file, 'path': content.thumbNail ?? ''},
        ],
      },
    ];

    final finalFields = <String, dynamic>{
      for (final entry in params.entries)
        if (entry.key != Params.video && entry.key != Params.thumbnail)
          entry.key: entry.value,
    };
    finalFields[Params.video] = '@s${steps.length - 2}.data';
    finalFields[Params.thumbnail] = '@s${steps.length - 1}.data';
    if (musicStep != null) {
      finalFields[Params.soundID] = '@s0.data.id';
    }
    steps.add({
      'kind': 'api',
      'url': WebService.addPostStory.addPostReel,
      'fields': finalFields,
    });

    final response = await UploadQueueService.instance.submit(steps,
        onProgress: (p) =>
            updateUploadingProgress(progress: (p * 100).clamp(0, 100)));
    if (response == null || response['__error'] != null) {
      deleteFiles([videoPath, content.thumbNail ?? '', extractAudioPath]);
      return failedResponseSnackBar(
          message: '${response?['__error'] ?? LKey.uploadFailed.tr}');
    }
    if (response['status'] != true) {
      deleteFiles([videoPath, content.thumbNail ?? '', extractAudioPath]);
      return failedResponseSnackBar(
          message: '${response['message'] ?? LKey.postFailed.tr}');
    }
    return PostModel.fromJson(response);
  }

  Future<XFile?> _loadProfileOrThumbnailImage(String? fallbackThumb) async {
    try {
      String profileImage = myUser?.profilePhoto ?? '';

      if (profileImage.isEmpty) {
        return null;
      }

      final file =
          await DefaultCacheManager().getSingleFile(profileImage.addBaseURL());
      Loggers.success('Loaded profile image from URL.');
      return XFile(file.path);
    } catch (e) {
      Loggers.error('Error loading profile image: $e');
    }

    Loggers.info('Using fallback thumbnail.');
    return XFile(fallbackThumb ?? '');
  }

  Future<PostModel?> _handleImageUpload(Map<String, dynamic> params) async {
    if (images.isEmpty) {
      Loggers.warning('No images selected for upload.');
      return failedResponseSnackBar(message: LKey.noImagesToUpload.tr);
    }

    Loggers.info('Starting image upload...');

    // Step 1: Apply filters if any
    List<XFile> filterImages = await Future.wait(
      images.map((image) async {
        bool isFilterApply = !listEquals(image.colorFilter, defaultFilter);
        if (isFilterApply) {
          Loggers.info('Applying color filter to image at ${image.media.path}');
          String outputPath =
              '$localPath${images.indexOf(image)}filter_image.jpg';
          bool? result = await _retrytechPlugin.applyFilterToImage(
              inputPath: image.media.path,
              filterValues: image.colorFilter,
              outputPath: outputPath);
          if (result == true) {
            Loggers.success('Filter applied: $outputPath');
            return XFile(outputPath);
          } else {
            Loggers.warning('Filter failed, using original image.');
          }
        }
        return XFile(image.media.path);
      }),
    );

    Loggers.info('Apply Filters : ${filterImages.map((e) => e.path)}');

    updateUploadingProgress(progress: 10);

    List<String> compressImages = [];

    // Step 2: Compress each image
    if (setting.value?.isCompress == 1) {
      for (int i = 0; i < filterImages.length; i++) {
        XFile? imageFile = filterImages[i];

        Loggers.info('Compressing image: ${imageFile.path}');
        XFile? _compressImageFile = await MediaPickerHelper.shared
            .compressImage(
                imageFile.path, '${localPath}compress_images_$i.jpg');
        if (_compressImageFile != null) {
          compressImages.add(_compressImageFile.path);
        } else {
          compressImages.add(imageFile.path);
        }
        Loggers.info('Uploading image: ${imageFile.path}');
      }
    } else {
      for (int i = 0; i < filterImages.length; i++) {
        compressImages.add(filterImages[i].path);
      }
    }

    updateUploadingProgress(progress: 30);

    Loggers.info('Compress image : ${compressImages.map((e) => e)}');

    // Step 3: Upload each image through the background queue.
    final steps = <Map<String, dynamic>>[
      for (final image in compressImages)
        {
          'kind': 'multipart',
          'url': WebService.setting.uploadFileGivePath,
          'fields': {},
          'files': [
            {'field': Params.file, 'path': image},
          ],
        },
    ];

    // Step 4: Final post fields reference each uploaded image path.
    final finalFields = <String, dynamic>{
      for (final entry in params.entries) entry.key: entry.value,
    };
    for (int i = 0; i < compressImages.length; i++) {
      finalFields['${Params.postImages}[$i]'] = '@s$i.data';
    }
    steps.add({
      'kind': 'api',
      'url': WebService.addPostStory.addPostFeedImage,
      'fields': finalFields,
    });

    // Delete temporary files
    final imgTemp = images.map((e) => e.media.path).toList() +
        filterImages.map((e) => e.path).toList() +
        compressImages;

    Loggers.info('Queueing final post...');

    final response = await UploadQueueService.instance.submit(steps,
        onProgress: (p) =>
            updateUploadingProgress(progress: (p * 100).clamp(0, 100)));
    deleteFiles(imgTemp);
    if (response == null || response['__error'] != null) {
      return failedResponseSnackBar(
          message: '${response?['__error'] ?? LKey.uploadFailed.tr}');
    }
    if (response['status'] != true) {
      return failedResponseSnackBar(
          message: '${response['message'] ?? LKey.postFailed.tr}');
    }
    return PostModel.fromJson(response);
  }

  Future<PostModel?> _handleVideoUpload(Map<String, dynamic> params) async {
    ImageWithFilter? videoData = video.value;
    if (videoData == null) {
      return failedResponseSnackBar(message: LKey.videoNotFound.tr);
    }
    Loggers.info('Starting video upload...');

    String inputVideoPath = videoData.media.path;
    XFile? finalThumbnailFile = videoData.thumbnail;
    bool isApplyFilter = !listEquals(videoData.colorFilter, defaultFilter);

    XFile? finalVideoFile;
    String outputVideoPath = '${localPath}filter_video.mp4';

    if (inputVideoPath.isEmpty) {
      Loggers.error('Input video path is empty');
      return null;
    }

    // Step 1: Apply color filter if present
    if (isApplyFilter) {
      bool? result = await _retrytechPlugin.applyFilterAndAudioToVideo(
          inputPath: inputVideoPath,
          outputPath: outputVideoPath,
          filterValues: videoData.colorFilter,
          shouldBothMusics: true);
      if (result == true) {
        Loggers.info('Applying color filter to video...');
        finalVideoFile = XFile(outputVideoPath);
        // Step 2: Extract thumbnail from the final video
        Loggers.info('Extracting thumbnail...');
        finalThumbnailFile = await MediaPickerHelper.shared
            .extractThumbnail(videoPath: finalVideoFile.path);
      } else {
        return failedResponseSnackBar(message: LKey.colorFilterFailed.tr);
      }
    } else {
      finalVideoFile = XFile(inputVideoPath);
      Loggers.info('No color Add, using original video.');
    }

    updateUploadingProgress(progress: 10);

    // Step 3: Optional compression
    if (setting.value?.isCompress == 1) {
      Loggers.info('Compressing video and thumbnail...');
      XFile? compressVideoFile =
          await MediaPickerHelper.shared.compressVideo(finalVideoFile.path, '');
      if (compressVideoFile != null) {
        finalVideoFile = compressVideoFile;
      } else {
        Loggers.error('Compression failed: null video');
      }

      XFile? compressThumbFile = await MediaPickerHelper.shared.compressImage(
          finalThumbnailFile.path, '${localPath}compress_video_thumb.jpg');
      if (compressThumbFile != null) {
        finalThumbnailFile = compressThumbFile;
      } else {
        Loggers.error('Compression failed: null Thumbnail');
      }
    }

    updateUploadingProgress(progress: 30);

    // Step 5: Upload through the background queue (survives app close).
    Loggers.info('Queueing video upload...');
    final steps = <Map<String, dynamic>>[
      {
        'kind': 'multipart',
        'url': WebService.setting.uploadFileGivePath,
        'fields': {},
        'files': [
          {'field': Params.file, 'path': finalVideoFile.path},
        ],
      },
      {
        'kind': 'multipart',
        'url': WebService.setting.uploadFileGivePath,
        'fields': {},
        'files': [
          {'field': Params.file, 'path': finalThumbnailFile.path},
        ],
      },
    ];
    final finalFields = <String, dynamic>{
      for (final entry in params.entries)
        if (entry.key != Params.video && entry.key != Params.thumbnail)
          entry.key: entry.value,
    };
    finalFields[Params.video] = '@s0.data';
    finalFields[Params.thumbnail] = '@s1.data';
    steps.add({
      'kind': 'api',
      'url': WebService.addPostStory.addPostFeedVideo,
      'fields': finalFields,
    });

    final vidTemp = [finalVideoFile.path, finalThumbnailFile.path];

    final response = await UploadQueueService.instance.submit(steps,
        onProgress: (p) =>
            updateUploadingProgress(progress: (p * 100).clamp(0, 100)));
    deleteFiles(vidTemp);
    if (response == null || response['__error'] != null) {
      return failedResponseSnackBar(
          message: '${response?['__error'] ?? LKey.uploadFailed.tr}');
    }
    if (response['status'] != true) {
      return failedResponseSnackBar(
          message: '${response['message'] ?? LKey.postFailed.tr}');
    }
    return PostModel.fromJson(response);
  }

  void updateUploadingProgress({
    required double progress,
  }) {
    dashboardController.onProgress.call(
      PostUploadingProgress(
        uploadType: _lastUploadType,
        progress: progress,
        type: CameraScreenType.post,
      ),
    );

    if (progress == 100) {
      _resetUploadingProgressAfterDelay();
    }
  }

  void _resetUploadingProgressAfterDelay() {
    Future.delayed(const Duration(seconds: 2), () {
      dashboardController.onProgress.call(
        PostUploadingProgress(
          uploadType: UploadType.none,
          progress: 0,
          type: CameraScreenType.post, // or use last type if needed
        ),
      );
    });
  }

  Future<PostModel?> failedResponseSnackBar({String? message}) async {
    _lastUploadType = UploadType.error;
    updateUploadingProgress(progress: 100);
    return null;
  }

  Future<void> deleteFiles(List<String?> paths) async {
    await Future(() async {
      for (final path in paths.whereType<String>()) {
        final file = File(path);
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (e) {
            Loggers.error('❌ Failed to delete: $path — $e');
          }
        }
      }
      Loggers.info('📁 Deleted files: $paths');
    });
  }

  onLocationTap(Places place) {
    selectedLocation.value = place;
  }

  onMediaTap(FeedPostType type) {
    commentHelper.detectableTextFocusNode.unfocus();
    switch (type) {
      case FeedPostType.image:
        selectImages();
        break;
      case FeedPostType.text:
        break;
      case FeedPostType.video:
        pickVideo();
        break;
    }
  }

  Future<void> selectImages() async {
    final int remainingSlots =
        setting.value?.maxImagesPerPost ?? AppRes.imageLimit - images.length;

    if (remainingSlots >= 2) {
      final List<XFile> imageFiles =
          await MediaPickerHelper.shared.multipleImages(
        limit: remainingSlots,
        maxWidth: AppRes.feedImageMaxWidth,
        maxHeight: AppRes.feedImageMaxHeight,
        imageQuality: AppRes.feedImageQuality,
      );

      images.addAll(imageFiles.map(
        (file) => ImageWithFilter(media: file, thumbnail: file),
      ));
    } else {
      final XFile? imageFile =
          await MediaPickerHelper.shared.pickImage(
        source: ImageSource.gallery,
        maxWidth: AppRes.feedImageMaxWidth,
        maxHeight: AppRes.feedImageMaxHeight,
        imageQuality: AppRes.feedImageQuality,
      );

      if (imageFile != null) {
        images.add(ImageWithFilter(media: imageFile, thumbnail: imageFile));
      }
    }
    if (images.isNotEmpty) {
      feedPostType.value = FeedPostType.image;
    }
  }

  void onDeleteSelectedImages() {
    if (images.isNotEmpty) {
      // Remove the selected file
      images.removeAt(selectedImageIndex.value);
      images.refresh();

      // Adjust the selected index only if files are not empty after removal
      if (images.isNotEmpty) {
        if (selectedImageIndex.value >= images.length) {
          selectedImageIndex.value = images.length - 1;
        }
      } else {
        // Reset index to 0 if all files are removed
        selectedImageIndex.value = 0;
        feedPostType.value = FeedPostType.text;
      }
    }
  }

  pickVideo() async {
    MediaFile? file =
        await MediaPickerHelper.shared.pickVideo(source: ImageSource.gallery);
    if (file != null) {
      video.value =
          ImageWithFilter(media: file.file, thumbnail: file.thumbNail);
      videoPlayerController.value =
          VideoPlayerController.file(File(file.file.path))
            ..initialize().then((value) => videoPlayerController.refresh());
    }
    feedPostType.value = FeedPostType.video;
  }

  void onChangeReelCover() async {
    XFile? file =
        await MediaPickerHelper.shared.pickImage(
      source: ImageSource.gallery,
      maxWidth: AppRes.feedImageMaxWidth,
      maxHeight: AppRes.feedImageMaxHeight,
      imageQuality: AppRes.feedImageQuality,
    );
    if (file != null) {
      Uint8List bytes = await file.readAsBytes();
      content.update((val) {
        val?.thumbnailBytes = bytes;
        val?.thumbNail = file.path;
      });
    }
  }

  void selectedVideoDelete() {
    video.value = null;
    videoPlayerController.value?.dispose();
    feedPostType.value = FeedPostType.text;
  }
}

enum FeedTagType {
  mention(AssetRes.icAt, LKey.mention),
  hashtag(AssetRes.icHashtag, LKey.hashtags),
  location(AssetRes.icLocation, LKey.location);

  final String image;
  final String titleKey;

  const FeedTagType(this.image, this.titleKey);

  String get title => titleKey.tr;
}

enum FeedPostType { image, text, video }

class ReelData {
  XFile? videoFile;
  XFile? thumbnailFile;
  Uint8List? thumbnailBytes;
  Color? bgColor;
  SelectedMusic? selectedMusic;
  int? videoDurationMs;
  Filters? selectedFilter;

  ReelData({
    required this.videoFile,
    required this.thumbnailFile,
    this.thumbnailBytes,
    this.videoDurationMs,
    this.bgColor,
    this.selectedFilter,
    this.selectedMusic,
  });

  ReelData copyWith({
    XFile? videoFile,
    XFile? thumbnailFile,
    Uint8List? thumbnailBytes,
    Color? bgColor,
    SelectedMusic? selectedMusic,
    int? audioStartDurationMs,
    int? videoDurationMs,
    Filters? selectedFilter,
  }) {
    return ReelData(
        videoFile: videoFile ?? this.videoFile,
        thumbnailFile: thumbnailFile ?? this.thumbnailFile,
        thumbnailBytes: thumbnailBytes ?? this.thumbnailBytes,
        bgColor: bgColor ?? this.bgColor,
        selectedMusic: selectedMusic ?? this.selectedMusic,
        videoDurationMs: videoDurationMs ?? this.videoDurationMs,
        selectedFilter: selectedFilter ?? this.selectedFilter);
  }
}

class ImageWithFilter {
  XFile media;
  XFile thumbnail;
  List<double> colorFilter;

  ImageWithFilter(
      {required this.media,
      this.colorFilter = defaultFilter,
      required this.thumbnail});
}

enum ImageWithFilterType {
  video,
  image;
}
