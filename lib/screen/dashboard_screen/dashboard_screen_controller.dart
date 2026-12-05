import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:nimiro/common/controller/ads_controller.dart';
import 'package:nimiro/common/controller/base_controller.dart';
import 'package:nimiro/common/controller/firebase_firestore_controller.dart';
import 'package:nimiro/common/service/supabase/chat_api_repository.dart';
import 'package:nimiro/common/manager/activity_tracker.dart';
import 'package:nimiro/common/manager/firebase_notification_manager.dart';
import 'package:nimiro/common/manager/logger.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/service/api/user_service.dart';
import 'package:nimiro/common/service/subscription/subscription_manager.dart';
import 'package:nimiro/common/widget/restart_widget.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/chat/chat_thread.dart';
import 'package:nimiro/model/general/settings_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/camera_screen/camera_screen.dart';
import 'package:nimiro/screen/feed_screen/feed_screen_controller.dart';
import 'package:nimiro/screen/gif_sheet/gif_sheet_controller.dart';
import 'package:nimiro/screen/profile_screen/widget/post_options_sheet.dart';
import 'package:nimiro/utilities/asset_res.dart';
import 'package:zego_express_engine/zego_express_engine.dart';

class DashboardScreenController extends BaseController
    with GetSingleTickerProviderStateMixin {
  List<String> bottomIconList = [
    AssetRes.icPost,
    AssetRes.icReel,
    '',
    AssetRes.icSearch,
    AssetRes.icProfile
  ];
  RxInt selectedPageIndex = 0.obs;
  RxDouble scaleValue = 1.0.obs;
  Function(int index)? onBottomIndexChanged;
  Rx<PostUploadingProgress> postProgress = Rx(PostUploadingProgress());
  Function(PostUploadingProgress progress) onProgress = (_) {};

  late AnimationController animationController;

  RxInt unReadCount = 0.obs;
  RxInt requestUnReadCount = 0.obs;

  ChatSubscription? _conversationsChannel;
  late Animation<double> scaleAnimation;
  User? user = SessionManager.instance.getUser();

  @override
  void onInit() {
    super.onInit();
    if (selectedPageIndex.value == 0) {
      SystemChrome.setSystemUIOverlayStyle(
          const SystemUiOverlayStyle(statusBarBrightness: Brightness.dark));
    }
    Get.put(GifSheetController());
    if (!Get.isRegistered<FirebaseFirestoreController>()) {
      Get.put(FirebaseFirestoreController.instance);
    }
    Get.put(AdsController());
    animationController = AnimationController(
        duration: const Duration(milliseconds: 200), vsync: this);
    scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: animationController, curve: Curves.easeInOut),
    )..addListener(() {
        scaleValue.value = scaleAnimation.value; // Update reactive scale value
      });
    onProgress = (progress) {
      postProgress.value = progress;
    };

    // Analytics: session tracking + batched content events.
    ActivityTracker.instance.start();
  }

  @override
  void onReady() async {
    super.onReady();
    SubscriptionManager.shared.subscriptionListener();

    // Run below in parallel
    _createZegoEngine();
    _fetchLanguageFromUser();
    _fetchUnReadCount();
    startCacheCleanupScheduler();
    _subscribeFollowUserIds();
    updateDummyUsers();
  }

  void startCacheCleanupScheduler() {
    UserService.instance.updateLastUsedAt();
    Timer.periodic(const Duration(minutes: 15), (_) {
      UserService.instance.updateLastUsedAt();
    });
  }

  @override
  void onClose() {
    animationController.dispose();
    if (_conversationsChannel != null) {
      ChatApiRepository.instance.unsubscribe(_conversationsChannel!);
    }
    super.onClose();
  }

  onChanged(int index) {
    // The center button is an action, not a page in the indexed stack.
    if (index == 2) {
      HapticFeedback.lightImpact();
      Get.bottomSheet(const PostOptionsSheet(), isScrollControlled: true);
      return;
    }
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        statusBarBrightness:
            index == 1 || index == 3 ? Brightness.dark : Brightness.light));
    if (index == 0) {
      onFeedPostScrollDown(index);
    }
    if (selectedPageIndex.value == index) return;
    HapticFeedback.lightImpact();
    onBottomIndexChanged?.call(index);
    selectedPageIndex.value = index;
    animationController
      ..reset()
      ..forward();
  }

  int get contentPageIndex {
    if (selectedPageIndex.value <= 1) return selectedPageIndex.value;
    return selectedPageIndex.value - 1;
  }

  onFeedPostScrollDown(int index) {
    if (selectedPageIndex.value != index) return;
    if (Get.isRegistered<FeedScreenController>()) {
      final controller = Get.find<FeedScreenController>();
      if (controller.posts.isNotEmpty && !controller.isLoading.value) {
        controller.postScrollController.animateTo(0.0,
            duration: const Duration(milliseconds: 150), curve: Curves.linear);
        controller.refreshKey.currentState?.show();
      }
    }
  }

  void _fetchUnReadCount() async {
    if (user?.id == null) return;
    await _recalculateUnread();
    _conversationsChannel =
        ChatApiRepository.instance.subscribeToUserConversations(
      userId: user!.id!,
      onChange: (event, data) => _recalculateUnread(),
    );
  }

  Future<void> _recalculateUnread() async {
    if (user?.id == null) return;
    try {
      final rows =
          await ChatApiRepository.instance.listConversationsForUser(user!.id!);
      final docs = rows.map((r) => ChatThread.fromJson(r)).toList();
      final totalUnread = docs.where((e) => (e.msgCount ?? 0) > 0).length;
      final requestUnread = docs
          .where((e) => (e.msgCount ?? 0) > 0 && e.chatType == ChatType.request)
          .length;
      unReadCount.value = totalUnread;
      requestUnReadCount.value = requestUnread;
    } catch (e) {
      Loggers.error("recalculateUnread failed: $e");
    }
  }

  Future<void> _createZegoEngine() async {
    Setting? appSetting = SessionManager.instance.getSettings();
    int appId = int.parse(appSetting?.zegoAppId ?? '0');
    if (appId == 0) {
      return Loggers.info('The Zego App ID is not configured.');
    }
    try {
      await ZegoExpressEngine.createEngineWithProfile(ZegoEngineProfile(
          appId, ZegoScenario.Default,
          appSign: appSetting?.zegoAppSign));
    } on MissingPluginException catch (e) {
      Loggers.error('Create Zego Engine : ${e.message}');
    }
  }

  Future<void> _fetchLanguageFromUser() async {
    // A language chosen on this device is authoritative. Only adopt the
    // account language on a fresh install where the user has not picked one
    // yet; otherwise a stale server value (for example when the update
    // request was cut short by the restart) would flip the UI on every
    // launch.
    final hasLocalChoice =
        SessionManager.instance.storage.read(SessionKeys.lang) != null;
    if (hasLocalChoice) return;

    final userLanguage = user?.appLanguage;
    if (userLanguage != 'ar' && userLanguage != 'en') return;

    final currentLanguage = SessionManager.instance.getLang();
    SessionManager.instance.setLang(userLanguage!);
    if (userLanguage == currentLanguage) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = Get.context;
      if (context != null) RestartWidget.restartApp(context);
    });
  }

  void _subscribeFollowUserIds() async {
    Future.wait([addUserInFirebase()]);
    for (int id in (user?.followingIds ?? [])) {
      // Delay slightly to avoid overloading FCM
      await Future.delayed(const Duration(milliseconds: 100));
      Future.wait([
        FirebaseNotificationManager.instance.subscribeToTopic(topic: '$id')
      ]);
    }
  }

  Future addUserInFirebase() async {
    if (Get.isRegistered<FirebaseFirestoreController>()) {
      Get.find<FirebaseFirestoreController>().addUser(user);
    } else {
      Get.put(FirebaseFirestoreController.instance).addUser(user);
    }
  }

  void updateDummyUsers() {
    List<DummyLive> dummyLives =
        SessionManager.instance.getSettings()?.dummyLives ?? [];
    if (dummyLives.isNotEmpty) {
      final controller = Get.find<FirebaseFirestoreController>();
      for (var element in dummyLives) {
        controller.updateUser(element.user);
      }
    }
  }
}

class PostUploadingProgress {
  final CameraScreenType type;
  final UploadType uploadType;
  final double progress;

  PostUploadingProgress(
      {this.type = CameraScreenType.post,
      this.progress = 0,
      this.uploadType = UploadType.none});
}

enum UploadType {
  none,
  finish,
  error,
  uploading;

  String title(CameraScreenType type) {
    switch (this) {
      case UploadType.none:
        return '';
      case UploadType.finish:
        return type == CameraScreenType.post
            ? LKey.postUploadSuccessfully.tr
            : LKey.storyUploadSuccess.tr;
      case UploadType.error:
        return LKey.uploadingFailed.tr;
      case UploadType.uploading:
        return type == CameraScreenType.post
            ? LKey.postIsBeginUploading.tr
            : LKey.storyIsBeginUploading.tr;
    }
  }
}
