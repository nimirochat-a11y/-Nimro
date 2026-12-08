import 'package:dismissible_page/dismissible_page.dart';
import 'package:figma_squircle_updated/figma_squircle.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nimiro/common/extensions/common_extension.dart';
import 'package:nimiro/common/extensions/string_extension.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/screen/qr_code_screen/qr_code_screen.dart';
import 'package:nimiro/common/widget/custom_image.dart';
import 'package:nimiro/common/widget/custom_popup_menu_button.dart';
import 'package:nimiro/common/widget/full_name_with_blue_tick.dart';
import 'package:nimiro/common/widget/gradient_border.dart';
import 'package:nimiro/common/widget/text_button_custom.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/post_story/post_model.dart';
import 'package:nimiro/model/user_model/user_model.dart';
import 'package:nimiro/screen/edit_profile_screen/edit_profile_screen.dart';
import 'package:nimiro/screen/follow_following_screen/follow_following_screen.dart';
import 'package:nimiro/screen/image_view_screen/image_view_screen.dart';
import 'package:nimiro/screen/level_screen/level_screen.dart';
import 'package:nimiro/screen/profile_screen/profile_screen_controller.dart';
import 'package:nimiro/screen/profile_screen/widget/profile_preview_interactive_screen.dart';
import 'package:nimiro/screen/profile_screen/widget/user_link_sheet.dart';
import 'package:nimiro/screen/settings_screen/settings_screen.dart';
import 'package:nimiro/utilities/asset_res.dart';
import 'package:nimiro/utilities/style_res.dart';
import 'package:nimiro/utilities/text_style_custom.dart';
import 'package:nimiro/utilities/theme_res.dart';

class ProfileUserHeader extends StatelessWidget {
  final ProfileScreenController controller;
  const ProfileUserHeader({super.key, required this.controller});
  @override
  Widget build(BuildContext context) {
    return Obx(
      () {
        User? user = controller.userData.value;
        bool isUserNotFound = controller.isUserNotFound.value;
        bool isMe = !isUserNotFound &&
            user?.id?.toInt() == SessionManager.instance.getUserID();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProfileCoverView(
              user: user,
              isUserNotFound: isUserNotFound,
              isMe: isMe,
              controller: controller,
              stats: [
                StatItem(
                    value: user?.followerCount ?? 0, label: LKey.followers.tr),
                StatItem(
                    value: user?.followingCount ?? 0, label: LKey.following.tr),
                StatItem(
                    value: user?.totalPostLikesCount ?? 0,
                    label: LKey.likes.tr),
              ],
              onStatsTap: (value) {
                if (isUserNotFound) {
                  return;
                }
                switch (value) {
                  case 0:
                    user?.checkIsBlocked(() {
                      Get.to(() => FollowFollowingScreen(
                          type: FollowFollowingType.follower, user: user));
                    });
                    break;
                  case 1:
                    user?.checkIsBlocked(() {
                      Get.to(() => FollowFollowingScreen(
                          type: FollowFollowingType.following, user: user));
                    });
                    break;
                  case 2:
                    break;
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 15.0, right: 15.0, top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  if (!isUserNotFound) UserBioView(user: user),
                  if (!isUserNotFound) UserLinkView(user: user),
                  isUserNotFound
                      ? const NoUserFoundButton()
                      : UserButtonView(
                          user: user, controller: controller, isMe: isMe)
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class ProfileCoverView extends StatelessWidget {
  final User? user;
  final bool isUserNotFound;
  final bool isMe;
  final ProfileScreenController controller;
  final List<StatItem> stats;
  final Function(int value) onStatsTap;
  const ProfileCoverView(
      {super.key,
      required this.user,
      required this.isUserNotFound,
      required this.isMe,
      required this.controller,
      required this.stats,
      required this.onStatsTap});

  static const double coverHeight = 130;
  static const double avatarSize = 90;
  static const double infoBlockExtra = 68;

  void _goEdit() =>
      Get.to(() => EditProfileScreen(onUpdateUser: controller.onUpdateUser));

  @override
  Widget build(BuildContext context) {
    bool isStoryAvailable = (user?.stories ?? []).isNotEmpty;
    bool isWatch = isStoryAvailable &&
        (user?.stories ?? []).every((element) => element.isWatchedByMe());
    GlobalKey previewKey = GlobalKey();
    RxBool isHeroEnable = false.obs;
    return SizedBox(
      height: coverHeight + (avatarSize / 2) + infoBlockExtra,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: () {
              final String? cover = user?.coverPhoto;
              if (!isUserNotFound && cover != null && cover.isNotEmpty) {
                context.pushTransparentRoute(ImageViewScreen(
                  images: [Images(image: cover)],
                  tag: 'profile-cover-${user?.id}',
                ));
              }
            },
            child: CustomImage(
              size: Size(MediaQuery.of(context).size.width, coverHeight),
              image: isUserNotFound ? '' : user?.coverPhoto?.addBaseURL(),
              radius: 0,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            right: 15,
            top: coverHeight - (avatarSize / 2),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                isUserNotFound
                    ? Image.asset(AssetRes.icUserPlaceholder,
                        width: avatarSize,
                        height: avatarSize,
                        fit: BoxFit.cover)
                    : GestureDetector(
                        onTap: () {
                          if (isStoryAvailable) {
                            controller.onStoryTap(isStoryAvailable);
                            return;
                          }
                          final String? photo = user?.profilePhoto;
                          if (user?.isBlock != true &&
                              photo != null &&
                              photo.isNotEmpty) {
                            context.pushTransparentRoute(ImageViewScreen(
                              images: [Images(image: photo)],
                              tag: 'profile-avatar-${user?.id}',
                            ));
                          }
                        },
                        onLongPressStart: (details) =>
                            isHeroEnable.value = true,
                        onLongPressEnd: (details) => isHeroEnable.value = false,
                        onLongPress: () {
                          user?.checkIsBlocked(() {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                  opaque: false,
                                  barrierColor: Colors.transparent,
                                  transitionDuration:
                                      const Duration(milliseconds: 300),
                                  pageBuilder: (_, __, ___) =>
                                      ProfilePreviewInteractiveScreen(
                                          user: user)),
                            );
                          });
                        },
                        child: Container(
                          key: previewKey,
                          width: avatarSize,
                          height: avatarSize,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            shape: SmoothRectangleBorder(
                              borderRadius:
                                  SmoothBorderRadius(cornerRadius: avatarSize),
                            ),
                            gradient: isStoryAvailable
                                ? (isWatch
                                    ? StyleRes.disabledGreyGradient(opacity: .5)
                                    : StyleRes.themeGradient)
                                : null,
                          ),
                          child: Container(
                            padding: EdgeInsets.all(isStoryAvailable ? 3 : 0),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isStoryAvailable
                                  ? whitePure(context)
                                  : Colors.transparent,
                            ),
                            child: Obx(
                              () => HeroMode(
                                enabled: isHeroEnable.value,
                                child: Hero(
                                  tag: 'profile-${user?.id}',
                                  child: CustomImage(
                                    size: !isStoryAvailable
                                        ? Size(avatarSize, avatarSize)
                                        : Size(
                                            avatarSize - 16, avatarSize - 16),
                                    image: user?.isBlock == true
                                        ? ''
                                        : user?.profilePhoto?.addBaseURL(),
                                    fullName: user?.fullname,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          if (!isUserNotFound)
            Positioned(
              left: 15,
              right: avatarSize + 30,
              top: coverHeight + 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  UserNameView(user: user),
                  const SizedBox(height: 6),
                  ProfileStatsRow(
                    userNotFound: false,
                    controller: controller,
                    user: user,
                    stats: stats,
                    onTap: onStatsTap,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ProfileStatsRow extends StatelessWidget {
  final User? user;
  final List<StatItem> stats;
  final Function(int value) onTap;
  final ProfileScreenController controller;
  final bool userNotFound;
  const ProfileStatsRow({
    super.key,
    required this.user,
    required this.stats,
    required this.onTap,
    required this.controller,
    required this.userNotFound,
  });
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(
        stats.length,
        (index) => Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              InkWell(
                onTap: () => onTap(index),
                child: StatColumn(
                    value: stats[index].value, label: stats[index].label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Individual Stat Column Widget
class StatColumn extends StatelessWidget {
  final num value;
  final String label;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  const StatColumn(
      {super.key,
      required this.value,
      required this.label,
      this.labelStyle,
      this.valueStyle});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value.toInt().numberFormat,
          style: valueStyle ??
              TextStyleCustom.outFitSemiBold600(
                color: textDarkGrey(context),
                fontSize: 15,
              ),
        ),
        const SizedBox(width: 4),
        Text(label.capitalize ?? '',
            style: labelStyle ??
                TextStyleCustom.outFitRegular400(
                  color: textDarkGrey(context),
                  fontSize: 15,
                )),
      ],
    );
  }
}

class UserNameView extends StatelessWidget {
  final User? user;
  const UserNameView({super.key, required this.user});
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FullNameWithBlueTick(
          username: user?.fullname,
          style: TextStyleCustom.unboundedSemiBold600(
              color: textDarkGrey(context), fontSize: 17),
          isVerify: user?.isVerify,
          iconSize: 22,
          child: user?.getLevel.id == null
              ? const SizedBox()
              : GradientBorder(
                  onPressed: () {
                    Get.to(() => LevelScreen(userLevels: user?.getLevel));
                  },
                  strokeWidth: 1.5,
                  radius: 30,
                  gradient: StyleRes.themeGradient,
                  child: Container(
                    height: 27,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                        borderRadius: SmoothBorderRadius(cornerRadius: 30),
                        color: themeAccentSolid(context).withValues(alpha: .1)),
                    alignment: Alignment.center,
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) => StyleRes.themeGradient
                          .createShader(
                              Rect.fromLTWH(0, 0, bounds.width, bounds.height)),
                      child: RichText(
                        text: TextSpan(
                          text: LKey.lvl.tr,
                          style: TextStyleCustom.outFitLight300(fontSize: 15),
                          children: [
                            TextSpan(
                                text: ' ${user?.getLevel.level ?? 0}',
                                style:
                                    TextStyleCustom.outFitBold700(fontSize: 15))
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        GestureDetector(
          onTap: () {
            final String? uname = user?.username;
            if (uname != null && uname.isNotEmpty) {
              uname.copyText;
            }
          },
          child: Text('@${user?.username ?? ''}',
              textDirection: TextDirection.ltr,
              style: TextStyleCustom.outFitLight300(
                  color: textLightGrey(context), fontSize: 16)),
        )
      ],
    );
  }
}

class UserLinkView extends StatelessWidget {
  final User? user;
  const UserLinkView({super.key, required this.user});
  @override
  Widget build(BuildContext context) {
    List<Link> links = user?.links ?? [];
    if (links.isNotEmpty) {
      return InkWell(
        onTap: () {
          user?.checkIsBlocked(() {
            if (links.length > 1) {
              Get.bottomSheet(UserLinkSheet(links: links),
                  isScrollControlled: true,
                  barrierColor: blackPure(context).withValues(alpha: .7));
            } else {
              (links.first.url ?? '').lunchUrlWithHttps;
            }
          });
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AssetRes.icLink,
                height: 20, width: 20, color: themeAccentSolid(context)),
            const SizedBox(width: 3),
            Expanded(
              child: Text(shortUrl,
                  style: TextStyleCustom.outFitRegular400(
                      fontSize: 15, color: themeAccentSolid(context))),
            )
          ],
        ),
      );
    } else {
      return const SizedBox();
    }
  }

  String get shortUrl {
    List<Link> links = user?.links ?? [];
    String firstLink = links.first.url ?? '';
    String andMore = '';
    if (firstLink.length >= 40) {
      int endCount = links.length > 1 ? 25 : 35;
      firstLink = '${firstLink.substring(0, endCount)}...';
    }
    if (links.length > 1) {
      andMore = ' & ${links.length - 1} ${LKey.more.tr.toLowerCase()}';
    }
    return '$firstLink$andMore';
  }
}

class UserBioView extends StatelessWidget {
  final User? user;
  const UserBioView({super.key, required this.user});
  @override
  Widget build(BuildContext context) {
    if ((user?.bio ?? '').isEmpty) {
      return const SizedBox();
    }
    return Text(
      user?.bio ?? '',
      // Emoji glyphs report much taller metrics than Noto Sans, which made
      // every bio line look double-spaced. Pinning the line height keeps the
      // spacing the same whether or not a line contains an emoji.
      style: TextStyleCustom.outFitRegular400(
              color: textDarkGrey(context), fontSize: 16)
          .copyWith(height: 1.35),
    );
  }
}

class UserButtonView extends StatelessWidget {
  final User? user;
  final ProfileScreenController controller;
  final bool isMe;
  const UserButtonView(
      {super.key,
      required this.user,
      required this.controller,
      required this.isMe});
  @override
  Widget build(BuildContext context) {
    User? user = controller.profileController.user;
    bool isBlock = (user?.isBlock == true &&
        user?.id != SessionManager.instance.getUserID());
    if (isMe) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20.0, top: 10),
        child: Row(
          children: [
            Expanded(
              child: TextButtonCustom(
                onTap: () => Get.to(() =>
                    EditProfileScreen(onUpdateUser: controller.onUpdateUser)),
                title: LKey.editProfile.tr,
                fontSize: 16,
                backgroundColor: blueFollow(context),
                titleColor: whitePure(context),
                horizontalMargin: 0,
                btnHeight: 45,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => Get.to(
                  () => SettingsScreen(onUpdateUser: controller.onUpdateUser)),
              child: Container(
                  height: 45,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: ShapeDecoration(
                    shape: SmoothRectangleBorder(
                        borderRadius: SmoothBorderRadius(
                            cornerRadius: 10, cornerSmoothing: 1)),
                    color: bgGrey(context),
                  ),
                  child: Icon(Icons.settings_outlined,
                      color: textDarkGrey(context))),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () {
                Get.to(() => const QrCodeScreen());
              },
              child: Container(
                  height: 45,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: ShapeDecoration(
                    shape: SmoothRectangleBorder(
                        borderRadius: SmoothBorderRadius(
                            cornerRadius: 10, cornerSmoothing: 1)),
                    color: bgGrey(context),
                  ),
                  child:
                      Image.asset(AssetRes.icQrCode_1, height: 21, width: 21)),
            )
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0, top: 10),
      child: Row(
        children: [
          Expanded(
            child: isBlock
                ? UnblockButton(
                    onTap: () => controller.toggleBlockUnblock(true))
                : RowButton(controller: controller, isMe: isMe, user: user),
          ),
          const SizedBox(width: 8),
          Obx(
            () => CustomPopupMenuButton(
                items: [
                  MenuItem(
                      user?.isBlock == true ? LKey.unBlock.tr : LKey.block.tr,
                      () {
                    controller.toggleBlockUnblock(user?.isBlock ?? false);
                  }),
                  MenuItem(LKey.report.tr, () => controller.reportUser(user)),
                  if (SessionManager.instance.isModerator.value == 1)
                    MenuItem(
                        user?.isFreez == 1 ? LKey.unFreeze.tr : LKey.freeze.tr,
                        () => controller.freezeUnfreezeUser(user?.isFreez == 1))
                ],
                child: Container(
                  height: 45,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: ShapeDecoration(
                    shape: SmoothRectangleBorder(
                        borderRadius: SmoothBorderRadius(
                            cornerRadius: 10, cornerSmoothing: 1)),
                    color: bgGrey(context),
                  ),
                  child: Image.asset(AssetRes.icMore, height: 21, width: 21),
                )),
          )
        ],
      ),
    );
  }
}

class NoUserFoundButton extends StatelessWidget {
  const NoUserFoundButton({super.key});
  @override
  Widget build(BuildContext context) {
    return TextButtonCustom(
      onTap: () {},
      title: LKey.userNotFound.tr,
      btnHeight: 40,
      backgroundColor: bgMediumGrey(context),
      fontSize: 15,
      radius: 8,
      titleColor: textLightGrey(context),
      margin: const EdgeInsets.only(bottom: 10, left: 40, right: 40, top: 20),
    );
  }
}

class UnblockButton extends StatelessWidget {
  final VoidCallback onTap;
  const UnblockButton({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return TextButtonCustom(
      onTap: onTap,
      title: LKey.unBlock.tr,
      fontSize: 16,
      backgroundColor: blueFollow(context),
      titleColor: whitePure(context),
      horizontalMargin: 0,
      btnHeight: 45,
    );
  }
}

class RowButton extends StatelessWidget {
  final bool isMe;
  final ProfileScreenController controller;
  final User? user;
  const RowButton({
    super.key,
    required this.isMe,
    required this.controller,
    this.user,
  });
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Obx(
            () {
              bool isFollowProgress =
                  controller.isFollowUnFollowInProcess.value;
              bool isFollowing = user?.isFollowing == true;
              bool showFollowBack = user?.isFollowBack ?? false;
              Color textColor =
                  isFollowing ? textLightGrey(context) : whitePure(context);
              return TextButtonCustom(
                onTap: () async {
                  if (!isFollowProgress) {
                    controller.followUnFollowUser();
                  }
                },
                title: isFollowing
                    ? LKey.unFollow.tr
                    : showFollowBack
                        ? LKey.followBack.tr
                        : LKey.follow.tr,
                fontSize: 16,
                backgroundColor:
                    isFollowing ? bgGrey(context) : blueFollow(context),
                titleColor: textColor,
                horizontalMargin: 0,
                btnHeight: 45,
                child: isFollowProgress
                    ? CupertinoActivityIndicator(radius: 10, color: textColor)
                    : null,
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        if (user?.receiveMessage == 1)
          Expanded(
            child: TextButtonCustom(
                onTap: () => controller.handlePublishOrMessageBtn(isMe),
                title: LKey.message.tr,
                fontSize: 16,
                backgroundColor: bgGrey(context),
                titleColor: textLightGrey(context),
                horizontalMargin: 0,
                btnHeight: 45),
          ),
      ],
    );
  }
}

// Stat Item Model
class StatItem {
  final num value;
  final String label;
  StatItem({required this.value, required this.label});
}
