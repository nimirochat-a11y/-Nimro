import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:nimiro/common/controller/profile_controller.dart';
import 'package:nimiro/common/extensions/string_extension.dart';
import 'package:nimiro/common/functions/distance_label.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/service/navigation/navigate_with_controller.dart';
import 'package:nimiro/common/widget/custom_popup_menu_button.dart';
import 'package:nimiro/common/widget/full_name_with_blue_tick.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/post_story/post_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/location_screen/location_screen.dart';
import 'package:nimiro/screen/post_screen/post_screen_controller.dart';
import 'package:nimiro/utilities/app_res.dart';
import 'package:nimiro/utilities/asset_res.dart';
import 'package:nimiro/utilities/text_style_custom.dart';
import 'package:nimiro/utilities/theme_res.dart';

class PostViewInfoHeader extends StatelessWidget {
  final Post post;
  final PostScreenController controller;
  final bool shouldShowPinOption;

  const PostViewInfoHeader(
      {super.key,
      required this.post,
      required this.controller,
      required this.shouldShowPinOption});

  @override
  Widget build(BuildContext context) {
    late ProfileController profileController;
    if (Get.isRegistered<ProfileController>(tag: '${post.userId}')) {
      profileController = Get.find<ProfileController>(tag: '${post.userId}');
    } else {
      profileController =
          Get.put(ProfileController(post.user), tag: '${post.userId}');
    }

    User? user = profileController.user;
    final metaStyle = TextStyleCustom.outFitMedium500(
        color: textDarkGrey(context), fontSize: 13);
    // Cairo reads lighter than Outfit at the same weight, so Arabic dates use
    // one step heavier to keep the name/date pair visually balanced.
    final isArabic = (Get.locale?.languageCode ?? 'ar') == 'ar';
    final dateStyle =
        isArabic ? metaStyle.copyWith(fontWeight: FontWeight.w600) : metaStyle;

    return Row(
      children: [
        const SizedBox(height: 38),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FullNameWithBlueTick(
                username: user?.fullname,
                iconSize: 18,
                isVerify: user?.isVerify,
                style: metaStyle,
                child: Text(
                    '${post.createdAt?.timeAgo ?? ''} '
                    '${(post.isPinned == 1 && shouldShowPinOption && post.userId == SessionManager.instance.getUserID()) ? AppRes.postPinIcon : ''}',
                    style: dateStyle),
                onTap: () {
                  NavigationService.shared.openProfileScreen(user);
                },
              ),
              if ((post.placeTitle ?? '').isNotEmpty)
                InkWell(
                  onTap: () {
                    Get.to(() => LocationScreen(
                        latLng: LatLng(post.placeLat?.toDouble() ?? 0,
                            post.placeLon?.toDouble() ?? 0),
                        placeTitle: post.placeTitle ?? ''));
                  },
                  child: Text(
                    post.placeTitle ?? '',
                    style: TextStyleCustom.outFitRegular400(
                        color: textDarkGrey(context), fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (post.nearbyLayer == 'near' &&
                  (post.distanceM != null || post.distanceKm != null))
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.near_me_rounded,
                          size: 12, color: textLightGrey(context)),
                      const SizedBox(width: 4),
                      Text(
                        nearbyDistanceLabel(
                          distanceKm: post.distanceKm,
                          distanceM: post.distanceM,
                          approximate: post.distanceApproximate ?? false,
                        ),
                        style: TextStyleCustom.outFitLight300(
                            color: textLightGrey(context), fontSize: 12),
                      ),
                    ],
                  ),
                )
            ],
          ),
        ),
        Obx(() {
          bool isModerator = SessionManager.instance.isModerator.value == 1;
          return CustomPopupMenuButton(
            items: _getMenuItems(isModerator, post, controller),
            child: Image.asset(
              AssetRes.icMore1,
              height: 26,
              width: 26,
              color: textLightGrey(context),
            ),
          );
        })
      ],
    );
  }

  // Helper function to get menu items
  List<MenuItem> _getMenuItems(
      bool isModerator, Post post, PostScreenController controller) {
    final isMyPost =
        post.userId?.toInt() == SessionManager.instance.getUserID();
    if (isMyPost) {
      return [
        if (shouldShowPinOption)
          MenuItem(post.isPinned == 0 ? LKey.pin.tr : LKey.unpin.tr,
              () => controller.handlePinUnpinPost(post.isPinned ?? 0)),
        MenuItem(LKey.delete.tr,
            () => controller.handleDelete(post, isModerator: false)),
      ];
    } else {
      return [
        MenuItem(LKey.report.tr, () => controller.handleReport(post)),
        if (isModerator)
          MenuItem(LKey.delete.tr,
              () => controller.handleDelete(post, isModerator: true)),
      ];
    }
  }
}
