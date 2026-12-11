import 'dart:async';

import 'package:get/get.dart';
import 'package:nimiro/common/controller/base_controller.dart';
import 'package:nimiro/utilities/app_res.dart';
import 'package:nimiro/common/controller/restriction_guard.dart';
import 'package:nimiro/common/extensions/common_extension.dart';
import 'package:nimiro/common/functions/debounce_action.dart';
import 'package:nimiro/common/manager/activity_tracker.dart';
import 'package:nimiro/common/manager/firebase_notification_manager.dart';
import 'package:nimiro/common/manager/haptic_manager.dart';
import 'package:nimiro/common/manager/logger.dart';
import 'package:nimiro/common/manager/report_manager.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/manager/share_manager.dart';
import 'package:nimiro/common/service/api/moderator_service.dart';
import 'package:nimiro/common/service/api/post_service.dart';
import 'package:nimiro/common/widget/confirmation_dialog.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/general/status_model.dart';
import 'package:nimiro/model/post_story/post_by_id.dart';
import 'package:nimiro/model/post_story/post_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/comment_sheet/comment_sheet.dart';
import 'package:nimiro/screen/comment_sheet/comment_sheet_controller.dart';
import 'package:nimiro/screen/gift_sheet/send_gift_sheet_controller.dart';
import 'package:nimiro/screen/profile_screen/profile_screen_controller.dart';

class PostScreenController extends BaseController {
  Timer? _debounce;

  bool _isLikeLoading = false;
  bool _isSavedLoading = false;

  User? get myUser => SessionManager.instance.getUser();
  Function triggerLikeAnim = () {}; // 🎯 Persisted here

  Rx<Post> postData;
  bool isFromSinglePostScreen;

  bool _isViewReported = false;
  DateTime? _visibleSince;

  PostScreenController(this.postData, this.isFromSinglePostScreen);

  void updatePost(Post post) {
    postData.value = post;
  }

  /// Fires once per post per session when the post becomes visible on
  /// screen: sends increaseViewsCount to the backend and bumps the
  /// displayed count locally.
  void reportView() {
    final id = postData.value.id;
    if (_isViewReported || id == null) return;
    _isViewReported = true;
    PostService.instance.increaseViewsCount(postId: id).then((value) {
      if (value.status == true) {
        postData.update((val) {
          val?.increaseViews();
        });
      }
    });
  }

  /// Called by the visibility detector every time the card enters or leaves
  /// the screen. Every appearance is an impression for the For You ranker and
  /// the time the post stayed visible is reported as attention time (the
  /// posts equivalent of reel watch time).
  void reportVisibility(bool visible) {
    final id = postData.value.id;
    if (id == null) return;

    if (visible) {
      if (_visibleSince == null) {
        _visibleSince = DateTime.now();
        ActivityTracker.instance
            .addContentEvent(postId: id, eventType: 'impression');
      }
      reportView();
      return;
    }

    _closeAttentionSegment(id);
  }

  /// Closes the current attention window and reports it: 3 seconds or more
  /// means the post got real attention (view), less than that means it was
  /// scrolled past quickly (skip).
  void _closeAttentionSegment(int id) {
    final start = _visibleSince;
    _visibleSince = null;
    if (start == null) return;

    // Time spent with the app in the background is not attention time.
    final backgroundedAt = ActivityTracker.instance.backgroundedAt;
    var end = DateTime.now();
    if (backgroundedAt != null && backgroundedAt.isAfter(start)) {
      end = backgroundedAt;
    }
    final millis = end.difference(start).inMilliseconds;
    if (millis < 1200) return; // the card was barely on screen
    final rawSeconds = (millis / 1000).round();
    final seconds = rawSeconds > 120 ? 120 : rawSeconds;
    if (seconds >= 3) {
      ActivityTracker.instance.addContentEvent(
          postId: id, eventType: 'view', watchSeconds: seconds);
    } else {
      ActivityTracker.instance.addContentEvent(
          postId: id, eventType: 'skip', watchSeconds: seconds);
    }
  }

  void onLike(Post? post) async {
    Loggers.success(post?.user?.appLanguage);
    // Restricted accounts: refuse before the optimistic heart toggle.
    if (RestrictionGuard.blockIfRestricted()) return;
    if (_isLikeLoading || post == null) return;
    _isLikeLoading = true;

    postData.update((val) {
      val?.likeToggle(!(post.isLiked ?? false));
    });

    try {
      await (post.isLiked ?? false
          ? _likePostApi(post)
          : _disLikePostApi(post));
    } finally {
      _isLikeLoading = false;
    }
  }

  Future<void> _likePostApi(Post? post) async {
    StatusModel model =
        await PostService.instance.likePost(postId: post?.id ?? -1);

    if (model.status == true) {
      if (post?.user?.notifyPostLike == 1 && myUser?.id != post?.userId) {
        print(post?.user?.toJson());
        FirebaseNotificationManager.instance.sendLocalisationNotification(
            LKey.activityLikedPost,
            type: NotificationType.post,
            body: NotificationInfo(id: post?.id),
            deviceType: post?.user?.device ?? 0,
            toUserId: post?.user?.id?.toString(),
            languageCode: post?.user?.appLanguage);
      }
    }
  }

  Future<void> _disLikePostApi(Post? post) async {
    await PostService.instance.disLikePost(postId: post?.id?.convertInt ?? -1);
  }

  void onComment(
      {PostByIdData? postByIdData, bool isFromNotification = false}) async {
    if (isFromSinglePostScreen) {
      if (Get.isRegistered<CommentSheetController>()) {
        final controller = Get.find<CommentSheetController>();
        controller.commentHelper.detectableTextFocusNode.requestFocus();
      }
    } else {
      Get.bottomSheet(
          CommentSheet(
              post: postData.value,
              isFromNotification: isFromNotification,
              comment: postByIdData?.comment,
              replyComment: postByIdData?.reply),
          isScrollControlled: true);
    }
  }

  void onSaved(Post? post) async {
    // Restricted accounts: refuse before the optimistic save toggle.
    if (RestrictionGuard.blockIfRestricted()) return;
    if (_isSavedLoading || post == null) return;
    _isSavedLoading = true;
    HapticManager.shared.light();
    postData.update((val) {
      val?.saveToggle(post.isSaved == true ? false : true);
    });
    try {
      DebounceAction.shared.call(() async {
        await ((post.isSaved ?? false)
            ? _savePostApi(post)
            : _unSavePostApi(post));
      });
    } finally {
      _isSavedLoading = false;
    }
  }

  Future<void> _savePostApi(Post? post) async {
    await PostService.instance.savePost(postId: post?.id?.convertInt ?? -1);
  }

  Future<void> _unSavePostApi(Post? post) async {
    await PostService.instance.unSavePost(postId: post?.id?.convertInt ?? -1);
  }

  Future<void> handlePinUnpinPost(int isPinned) async {
    final post = postData.value;
    if (post.id == null) return;

    // Preferred path: the profile screen is open underneath (opened from a
    // profile), so let it update its lists.
    if (Get.isRegistered<ProfileScreenController>(
        tag: ProfileScreenController.tag)) {
      final controller =
          Get.find<ProfileScreenController>(tag: ProfileScreenController.tag);

      if (isPinned == 0) {
        await controller.updatePinPost(post);
      } else {
        await controller.updateUnPinPost(post);
      }
      return;
    }

    // Fallback: the post was opened from anywhere else (feed, explore,
    // nearby...). Previously the tap was silently ignored here because the
    // profile controller was not registered — pinning appeared broken.
    final StatusModel response = isPinned == 0
        ? await PostService.instance.pinPost(postId: post.id!.convertInt)
        : await PostService.instance.unpinPost(postId: post.id!.convertInt);

    if (response.status == true) {
      post.isPinned = isPinned == 0 ? 1 : 0;
      postData.refresh();
      if (isPinned == 0) {
        showSnackBar(LKey.postPinned.tr);
      }
    } else {
      final msg = response.message ?? '';
      if (msg.toLowerCase().contains('you can pin')) {
        showSnackBar(LKey.pinLimitExceeded.trParams({
          'pin_count':
              '${SessionManager.instance.getSettings()?.maxPostPins ?? AppRes.maxPinFeed}'
        }));
      } else {
        showSnackBar(LKey.somethingWentWrong.tr);
      }
    }
  }

  bool _isRepostLoading = false;

  void onRepost(Post? post) async {
    // Restricted accounts: refuse before the optimistic repost toggle.
    if (RestrictionGuard.blockIfRestricted()) return;
    if (_isRepostLoading || post == null || post.id == null) return;
    if (post.userId == SessionManager.instance.getUserID()) return;
    _isRepostLoading = true;
    HapticManager.shared.light();
    final bool target = !(postData.value.isReposted ?? false);
    postData.update((val) => val?.repostToggle(target));
    try {
      final StatusModel model = target
          ? await PostService.instance.repostPost(postId: post.id!.toInt())
          : await PostService.instance.unRepostPost(postId: post.id!.toInt());
      if (model.status != true) {
        postData.update((val) => val?.repostToggle(!target));
        showSnackBar(model.message);
      }
    } catch (e) {
      postData.update((val) => val?.repostToggle(!target));
      Loggers.error('Repost failed: $e');
    } finally {
      _isRepostLoading = false;
    }
  }

  Future<void> handleShare() async {
    Post _post = postData.value;
    if (_post.id == null) {
      return Loggers.error('Invalid Post ID : ${_post.id}');
    }

    ShareManager.shared.showCustomShareSheet(
        post: _post,
        keys: ShareKeys.post,
        onShareSuccess: () {
          postData.update((val) => val?.increaseShares(1));
        });
  }

  void handleDelete(Post post, {required bool isModerator}) async {
    Get.bottomSheet(
      ConfirmationSheet(
          title: LKey.deletePostTitle.tr,
          onTap: () => _deletePost(post, isModerator: isModerator),
          description: LKey.deletePostMessage.tr),
    );
  }

  void _deletePost(Post post, {required bool isModerator}) async {
    showLoader();
    StatusModel model;
    if (isModerator) {
      model =
          await ModeratorService.instance.moderatorDeletePost(postId: post.id);
    } else {
      model = await PostService.instance.deletePost(postId: post.id);
    }
    stopLoader();
    if (model.status == true) {
      if (Get.isRegistered<ProfileScreenController>(
          tag: ProfileScreenController.tag)) {
        final controller =
            Get.find<ProfileScreenController>(tag: ProfileScreenController.tag);
        controller.posts.removeWhere((element) => element.id == post.id);
        postData.value = Post();
        Get.delete<PostScreenController>(tag: '${post.id}');
      }
    }
  }

  void handleReport(Post? post) {
    ReportManager.reportPost(post?.id);
  }

  void notifyCommentSheet(PostByIdData? data) {
    if (data != null && (data.comment != null || data.reply != null)) {
      DebounceAction.shared.call(() {
        onComment(postByIdData: data, isFromNotification: true);
      }, milliseconds: 1000);
    }
  }

  void onGiftTap(Post? post) {
    GiftManager.openGiftSheet(
      userId: post?.userId ?? -1,
      onCompletion: (giftManager) {
        GiftManager.showAnimationDialog(giftManager.gift);
        GiftManager.sendNotification(post);
      },
    );
  }

  @override
  void onClose() {
    super.onClose();
    _debounce?.cancel();
    // Do not lose the attention the user gave to a post that was still on
    // screen when this card was disposed.
    final id = postData.value.id;
    if (id != null && _visibleSince != null) {
      _closeAttentionSegment(id);
    }
  }
}
