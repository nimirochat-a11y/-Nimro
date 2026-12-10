import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import 'package:retrytech_plugin/retrytech_plugin.dart';
import 'package:nimiro/common/controller/base_controller.dart';
import 'package:nimiro/common/extensions/list_extension.dart';
import 'package:nimiro/common/extensions/string_extension.dart';
import 'package:nimiro/common/manager/logger.dart';
import 'package:nimiro/common/manager/screenshot_manager.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/service/api/post_service.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/chat/chat_thread.dart';
import 'package:nimiro/model/chat/message_data.dart';
import 'package:nimiro/model/general/settings_model.dart';
import 'package:nimiro/model/general/status_model.dart';
import 'package:nimiro/model/post_story/post_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/chat_screen/chat_screen_controller.dart';
import 'package:nimiro/screen/share_sheet_widget/share_sheet_widget.dart';
import 'package:nimiro/screen/share_sheet_widget/widget/more_user_sheet.dart';
import 'package:nimiro/utilities/app_res.dart';
import 'package:nimiro/utilities/firebase_const.dart';

class ShareSheetWidgetController extends BaseController {
  FirebaseFirestore db = FirebaseFirestore.instance;
  User? myUser = SessionManager.instance.getUser();
  RxList<ChatThread> chatsUsers = <ChatThread>[].obs;
  RxList<ChatThread> filterChatsUsers = <ChatThread>[].obs;
  RxList<ChatThread> selectedConversation = <ChatThread>[].obs;
  Post? post;

  StreamSubscription<QuerySnapshot<ChatThread>>? usersListen;
  Function()? onCallBack;
  final RetrytechPlugin _retrytechPlugin = RetrytechPlugin();

  Setting? get setting => SessionManager.instance.getSettings();

  ShareSheetWidgetController(this.post, this.onCallBack);

  Rx<String> waterMarkPath = ''.obs;
  GlobalKey screenShotKey = GlobalKey();

  @override
  void onInit() {
    super.onInit();
    _fetchUsers();
  }

  @override
  void onReady() {
    _prepareWatermark();
    super.onReady();
  }

  /// Makes sure the watermark overlay file is ready. The server-provided
  /// watermark image is optional: when it is missing or fails to download,
  /// the overlay falls back to the default logo + @username rendered in the
  /// share sheet, so downloads never fail just because of the image.
  Future<void> _prepareWatermark() async {
    final url = (setting?.watermarkImage ?? '').addBaseURL();
    if (url.isNotEmpty) {
      try {
        final file = await DefaultCacheManager().getSingleFile(url);
        if (file.path.isNotEmpty) {
          waterMarkPath.value = file.path;
        }
      } catch (e) {
        Loggers.error('Watermark image download failed: $e');
      }
    }

    // Capture the rendered overlay (image + @username) with a few retries so
    // a slow first frame can never leave the download without a watermark.
    for (int attempt = 0; attempt < 4; attempt++) {
      await Future.delayed(const Duration(milliseconds: 300));
      try {
        final shot = await ScreenshotManager.captureScreenshot(screenShotKey);
        if (shot != null && shot.path.isNotEmpty) {
          waterMarkPath.value = shot.path;
          return;
        }
      } catch (e) {
        Loggers.error('Watermark capture attempt $attempt failed: $e');
      }
    }
  }

  @override
  void onClose() {
    usersListen?.cancel();
    super.onClose();
  }

  void _fetchUsers() {
    usersListen = db
        .collection(FirebaseConst.users)
        .doc(myUser?.id.toString())
        .collection(FirebaseConst.usersList)
        .withConverter(
            fromFirestore: (snapshot, options) =>
                ChatThread.fromJson(snapshot.data()!),
            toFirestore: (ChatThread value, options) => value.toJson())
        .where(FirebaseConst.isDeleted, isEqualTo: false)
        .orderBy(FirebaseConst.id, descending: true)
        .snapshots()
        .listen((event) {
      for (var change in event.docChanges) {
        final ChatThread? user = change.doc.data();
        if (user == null) continue;
        switch (change.type) {
          case DocumentChangeType.added:
            if (user.chatType == ChatType.approved) {
              chatsUsers.add(user);
              filterChatsUsers.add(user);
            }
            break;
          case DocumentChangeType.modified:
          case DocumentChangeType.removed:
        }
      }
    });
  }

  void onUserTap(ChatThread conversation) {
    if (selectedConversation.contains(conversation)) {
      selectedConversation.remove(conversation);
      return;
    } else {
      if (selectedConversation.length >= AppRes.shareChatLimit) {
        return showSnackBar(LKey.shareLimitMessage
            .trParams({'share_chat_limit': AppRes.shareChatLimit.toString()}));
      }
      selectedConversation.add(conversation);
    }
  }

  void onMoreTap() {
    Get.bottomSheet(const MoreUserSheet(), isScrollControlled: true);
  }

  onSearchUser(String value) {
    filterChatsUsers.value =
        chatsUsers.search(value, (p0) => p0.chatUser?.username ?? '');
  }

  void onShareSheetBottomBtnTap(ShareOption type, String link,
      {Post? post}) async {
    final postId = post?.id;

    Future<void> _handleUrlLaunch(String url, {String? fallbackUrl}) async {
      final result = await url.lunchUrl;
      Loggers.info('Handle Url launch : ${result.message}');

      Get.back();
      if (result.status == true) {
        if (post != null) {
          increaseShareCount(postId);
        }
      } else if (result.message == 'ACTIVITY_NOT_FOUND' &&
          fallbackUrl != null) {
        fallbackUrl.lunchUrl;
      }
    }

    switch (type) {
      case ShareOption.whatsapp:
        await _handleUrlLaunch(type.value(link), fallbackUrl: AppRes.whatsappPlayStoreLink);
        break;

      case ShareOption.instagram:
        if (Platform.isIOS) {
          final result = await type.value(link).lunchUrl;
          Get.back();
          if (result.status == true) {
            increaseShareCount(postId);
          } else if (result.message == 'ACTIVITY_NOT_FOUND') {
            showSnackBar(LKey.instagramNotInstalled.tr);
          }
        } else {
          try {
            final success = await _retrytechPlugin.shareToInstagram(link);
            if (success == true) {
              increaseShareCount(postId);
            }
          } on PlatformException {
            await AppRes.instagramPlayStoreLink.lunchUrl;
          } finally {
            Get.back();
          }
        }
        break;

      case ShareOption.telegram:
        await _handleUrlLaunch(
          type.value(link),
          fallbackUrl: AppRes.telegramPlayStoreLink,
        );
        break;

      case ShareOption.download:
        _downloadReel(post);
        break;

      case ShareOption.share:
        // Future implementation
        break;

      case ShareOption.more:
        // Future implementation
        break;

      case ShareOption.copy:
        // Future implementation
        break;
    }
  }

  Future<void> _downloadReel(Post? reel) async {
    final isWatermarkEnabled = setting?.watermarkStatus == 1;
    if (isWatermarkEnabled && waterMarkPath.isEmpty) {
      // The overlay is captured from the visible share sheet, so this must
      // finish before the sheet closes.
      await _prepareWatermark();
    }
    Get.back();
    downloadReel(reel);
  }
  void downloadReel(Post? reel) async {
    final videoUrl = reel?.video?.addBaseURL() ?? '';
    if (videoUrl.isEmpty) {
      return Loggers.error('Video not found');
    }

    try {
      // Download video file
      String videoInputPath =
          (await DefaultCacheManager().getSingleFile(videoUrl)).path;
      String finalOutput = videoInputPath;
      // Watermarking (if enabled)
      final isWatermarkEnabled = setting?.watermarkStatus == 1;

      if (isWatermarkEnabled) {
        if (waterMarkPath.isEmpty) {
          // Last-resort preparation (the sheet may already be closed here).
          await _prepareWatermark();
        }
        if (waterMarkPath.isEmpty) {
          stopSnackBar();
          showSnackBar(LKey.downloadingFailed.tr);
          Loggers.error('Watermark overlay unavailable, download aborted');
          return;
        }

        // Write next to the cached input: the cache directory is always
        // writable and is the same place the original video (which saves
        // fine) lives. Writing into the documents dir used to leave the
        // file missing for the gallery step (FileNotFoundException).
        final outputPath =
            '$videoInputPath.wm_${DateTime.now().millisecondsSinceEpoch}.mp4';

        bool? result = await _retrytechPlugin.addWaterMarkInVideo(
            inputPath: videoInputPath,
            thumbnailPath: waterMarkPath.value,
            username: '@${reel?.user?.username ?? AppRes.appName}',
            outputPath: outputPath);

        if (result != true) {
          // Never save the un-watermarked video silently: the user asked for
          // a watermark, so an encoder failure must surface as a failure.
          stopSnackBar();
          showSnackBar(LKey.downloadingFailed.tr);
          Loggers.error('Watermark encoding failed, download aborted');
          return;
        }

        // The plugin reports success only after the export completes, but
        // verify the file is really there before handing it to the gallery.
        final outputFile = File(outputPath);
        if (!outputFile.existsSync() || outputFile.lengthSync() == 0) {
          stopSnackBar();
          showSnackBar(LKey.downloadingFailed.tr);
          Loggers.error('Watermark output missing after encoding');
          return;
        }

        finalOutput = outputPath;
      }

      // Save to gallery
      try {
        await Gal.putVideo(finalOutput);
      } catch (e) {
        Loggers.error('Gallery save error: $e');
        stopSnackBar();
        showSnackBar(LKey.downloadingFailed.tr);
        return;
      }

      // Clean the temporary watermarked copy, keep the cache original.
      if (finalOutput != videoInputPath) {
        try {
          await File(finalOutput).delete();
        } catch (_) {}
      }

      stopSnackBar();
      showSnackBar(LKey.downloadCompletedSuccessfully.tr);
      Loggers.info(LKey.downloadCompletedSuccessfully.tr);
    } catch (e) {
      Loggers.error('Download error: $e');
    }
  }

  void onSendChat(Post? post) async {
    Get.back();
    showSnackBar(LKey.postSentSuccessfully.tr);
    final controller = Get.find<ShareSheetWidgetController>();
    for (var element in controller.selectedConversation) {
      final controller = Get.put(ChatScreenController(element.obs),
          tag: '${element.conversationId}');
      await controller.sendMessageToFireStore(
          type: MessageType.post,
          postMessage: jsonEncode(post?.toJsonForChat()));

      await Get.delete<ChatScreenController>(tag: '${element.conversationId}');
      increaseShareCount(post?.id);
    }
  }

  void increaseShareCount(int? postId) async {
    StatusModel response =
        await PostService.instance.increaseShareCount(postId: postId);
    if (response.status == true) {
      onCallBack?.call();
    }
  }
}
