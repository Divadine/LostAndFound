import 'package:flutter/material.dart';
import 'package:lost_and_found/shared_widgets/app_cached_widget.dart';
import 'package:lost_and_found/shared_widgets/app_container.dart';
import 'package:lost_and_found/shared_widgets/app_icon_widget.dart';
import 'package:lost_and_found/shared_widgets/app_text.dart';
import 'package:lost_and_found/shared_widgets/match_badge.dart';
import 'package:lost_and_found/utils/app_colors.dart';
import 'package:lost_and_found/utils/app_dialog.dart';
import 'package:lost_and_found/utils/app_images.dart';
import 'package:lost_and_found/utils/app_routes.dart';
import 'package:lost_and_found/utils/app_ui_helper.dart';
import 'package:lost_and_found/utils/app_utils.dart';

class ItemCard extends StatelessWidget {
  final String imgUrl;
  final String postId;
  final String? profileName;
  final Color? bg;
  final String title;
  final String location;
  final String? time;
  final int? foundCount;
  final String? profileUrl;
  final int? percentageMatch;
  final String date;
  final List<String>? enquiredProfile;
  final String? newMessageCount;
  final int? enquiriesCount; // NEW
  final bool isFromEnquiry;
  final bool isFound;
  final String? description;
  final void Function() onTap;
  final void Function()? onEnquiryTap; // NEW
  final String? profileId;
  final bool? isFromHomePage;
  final bool showPostId;
  final bool isTopAvailabilityCard;
  final double? imageWidth;
  final int? postIntId; // NEW — numeric id for API calls
  final String? categoryName; // NEW
  final void Function(int)? onDeleted; // NEW — refresh trigger after successful delete
  final VoidCallback? onViewAll;
  final int? status;
  final bool showClosedStamp;
  final bool hideClosedFooter; // NEW — hides "Closed / View Details" strip

  const ItemCard({
    super.key,
    required this.imgUrl,
    required this.title,
    required this.location,
    this.foundCount,
    this.profileUrl,
    this.percentageMatch,
    required this.date,
    this.profileName,
    this.enquiredProfile,
    this.newMessageCount,
    this.enquiriesCount, // NEW
    this.isFromEnquiry = false,
    this.isFound = false,
    this.description,
    required this.postId,
    this.time,
    required this.onTap,
    this.onEnquiryTap, // NEW
    this.bg,
    this.profileId,
    this.isFromHomePage,
    required this.showPostId,
    this.isTopAvailabilityCard = false,
    this.imageWidth,
    this.postIntId,
    this.categoryName, // NEW
    this.onDeleted,
    this.onViewAll,
    this.status,
    this.showClosedStamp = true,
    this.hideClosedFooter = false, // NEW
  });

  String _fullUrl(String? url) {
  final u = (url ?? '').trim();
  if (u.isEmpty || u.toLowerCase() == 'null') return '';
  if (u.startsWith('http://') || u.startsWith('https://')) return u;
  final path = u.startsWith('/') ? u.substring(1) : u;
  return 'https://lost-and-found.skyraantech.com/backend/$path';
  }

@override
Widget build(BuildContext context) {

    //final isClosed = status == 2;
    final profileImgUrl = _fullUrl(profileUrl);
    final cardBg = bg ?? AppColors.white;
    final borderColor = Colors.transparent;

    final isJewellery = categoryName?.toLowerCase() == 'jewellery & valuables';

    // Image frame settings (white ring around the photo)
    const double framePadding = 4;
    final double frameWidth = imageWidth ??  (AppUtils.isTab ? 200 : 140);;
     double frameHeight = AppUtils.isTab ? 150 :  100;

    // ============================================================
    // FIX: Enquires card visibility must be based ONLY on the
    // actual enquiries count for this post — never on matching
    // count, newMessageCount, or enquiredProfile alone.
    // Also ensuring it only shows for Found posts.
    // ============================================================
    final hasEnquiry = isFound && enquiriesCount != null && enquiriesCount! > 0;



    return GestureDetector(
      onTap: onTap,
      child: AppContainer(
        bgColor: cardBg,
        color: borderColor,
        widget: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (percentageMatch != null ||
                profileName != null ||
                profileUrl != null ||
                profileId != null) ...[
              Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: status == 2
                      ? Colors.transparent
                      : AppColors.grey.withAlpha(20),
                  borderRadius: BorderRadius.only(
                    bottomRight: Radius.circular(15),
                    bottomLeft: Radius.circular(15),
                    topRight: Radius.circular(10),
                    topLeft: Radius.circular(10),
                  ),
                ),
                child: Row(
                  spacing: 15,
                  // mainAxisAlignment: MainAxisAlignment.spaceAround,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 30,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.white,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: profileImgUrl.isNotEmpty
                          ? AppCachedNetworkImage(
                              imageUrl: profileImgUrl,
                              fit: BoxFit.cover,
                              borderRadius: BorderRadius.circular(20),
                              errorWidget: const Icon(Icons.person, size: 30),
                            )
                          : const Icon(Icons.person, size: 30),
                    ).padVertical(5),
                    if (profileName != null && profileName!.trim().isNotEmpty)
                      Flexible(
                        child: AppText(
                          text: profileName!,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: AppColors.primaryColor,
                          maxLine: 1,
                          textOverflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (profileId != null && profileId!.trim().isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: status == 2
                              ? AppColors.white.withAlpha(100)
                              : AppColors.lightBlue_3,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: AppText(
                          text: 'ID : ${profileId ?? '-'}',
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
                          color: AppColors.primaryColor,
                        ),
                      ),
                   const Expanded(child: SizedBox()),
                    // if (percentageMatch != null)
                    //   MatchBadge(percentage: percentageMatch!),
                    if (percentageMatch != null) ...[
                      // const Spacer(),
                      MatchBadge(
                        percentage: percentageMatch!,
                      ),
                      // const SizedBox(width: 5),
                    ],
                  ],
                ).padHorizontal(18),
              ),
            ],
            Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ---- Image inside a white framed container ----
                    Container(
                      height:frameHeight,
                      width: frameWidth,
                      padding: const EdgeInsets.all(framePadding),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(30),
                            blurRadius: 0,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: imgUrl.trim().isEmpty
                            ? Container(
                          color: AppColors.grey.withAlpha(20),
                          child: Image.asset(
                            AssetImages.box_image,
                            width: frameWidth - (framePadding * 2),
                            height: frameHeight - (framePadding * 2),
                            fit: BoxFit.cover,
                          ),
                        )
                            : AppCachedNetworkImage(
                          imageUrl: imgUrl,
                          width: frameWidth - (framePadding * 2),
                          height: frameHeight - (framePadding * 2),
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    SizedBox(width: AppUtils.isTab ? 25 : 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 5,
                        children: [
                          AppText(
                            text: title,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.primaryColor,
                          ),
                          if (showPostId)
                            AppText(
                              text: "Posted ID : $postId",
                              fontWeight: FontWeight.w400,
                              fontSize: 10,
                              color: AppColors.grey,
                            ),
                          SizedBox(height: 5),
                          AppText(
                            text: location,
                            fontWeight: FontWeight.w400,
                            fontSize: 12,
                            maxLine: 1,
                            textOverflow: TextOverflow.ellipsis,
                            color: AppColors.black,
                          ),
                          AppText(
                            text: '${isFound ? 'Found' : 'Lost'} on $date',
                            fontWeight: FontWeight.w400,
                            fontSize: 12,
                            color: AppColors.black,
                          ),
                        ],
                      ),
                    ),
                    if (profileUrl == null &&
                        !isFromEnquiry &&
                        postIntId != null &&
                        status != 2)
                      PopupMenuButton(
                        color: AppColors.white,

                        icon: AppIconWidget(assetPath: AssetImages.more,),
                        offset: const Offset(0, 40),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            height: 0,
                            value: 'delete',
                            //height: 25
                            child: Container(

                              width: double.infinity,
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: AppColors.fieldGrey.withAlpha(50)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: AppText(
                                text: 'Delete',
                                color: AppColors.red,
                                fontSize: 14,
                                textAlign: TextAlign.center,
                              ).pad(),
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'delete') {
                            // print('DELETE TAPPED — postIntId: $postIntId');
                            AppDialogue.showPopup(
                              context: context,
                              content: SizedBox(
                                width: 500,
                                child: DeletePostReasonsDialog(
                                  postId: postIntId!,
                                  onDeleted: onDeleted,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                  ],
                ).pad(),
                if (status == 2 && showClosedStamp)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10), // Moves the stamp down slightly
                            child: Transform.rotate(
                              angle: -0.3, // Slight tilt
                              child: Image.asset(
                                AssetImages.closed,
                                width: 130, // Reduced width to ensure it stays within bounds
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (time != null && time!.isNotEmpty && (isFromHomePage ?? false))
              Row(
                children: [
                  Spacer(),
                  AppText(
                    text: "Posted : $time",
                    fontWeight: FontWeight.w400,
                    fontSize: 11,
                    color: AppColors.grey,
                  ).padRight(10),
                ],
              ),
            SizedBox(height: 10),
            // ============================================================
            // "Available Matching" card — unchanged logic, still driven
            // by foundCount, not affected by this fix.
            // ============================================================
            if (foundCount != null && status != 2 && !isFound && !isJewellery)
              GestureDetector(
                onTap: onViewAll,
                child: Container(
                  height: 35,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    //border: Border.all(color: AppColors.primaryColor),
                    color: AppColors.viewAll,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: GestureDetector(
                    onTap: onViewAll,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: 20,
                      children: [
                        Flexible(
                          child: AppText(
                            text:
                            'Available Matching item - $foundCount founded',
                            fontSize: 12,
                            maxLine: 1,
                            textOverflow: TextOverflow.ellipsis,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Row(
                          spacing: 10,
                          children: [
                            AppText(
                              text: 'View All',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primaryColor,
                            ),
                            AppIconWidget(
                              assetPath: AssetImages.iosForward,
                              color: AppColors.primaryColor,
                            ),
                          ],
                        ),
                      ],
                    ).padHorizontal(),
                  ),
                ).pad(),
              ),
            // ============================================================
            // FIX: "Enquires" card — visibility now driven ONLY by
            // hasEnquiry (isFound && enquiriesCount > 0).
            // ============================================================
            if (hasEnquiry && status != 2 && !isJewellery)
              Container(
                height: 35,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.viewAll,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText(
                      text: 'Enquirers ',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.secondaryBlack,
                    ),
                    if (enquiredProfile != null && enquiredProfile!.isNotEmpty)
                      EnquiredPersonsAvatar(images: enquiredProfile!),
                    GestureDetector(
                      onTap: onEnquiryTap,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 10,
                        children: [
                          if (newMessageCount != null &&
                              newMessageCount != '0') ...[
                            AppText(
                              text: 'New Messages',
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: AppColors.grey,
                            ),
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primaryColor,
                              ),
                              child: Center(
                                child: AppText(
                                  text: newMessageCount!,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ],
                          AppIconWidget(
                            assetPath: AssetImages.iosForward,
                            color: AppColors.primaryColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ).padHorizontal(),
              ).pad(),
            // CHANGED: strip hidden when hideClosedFooter is true
            if (status == 2 && !hideClosedFooter)
              Container(
                height: 38,
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.closedColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText(
                      text: 'Closed',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.green,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          text: 'View Details',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 4),
                        AppIconWidget(
                          assetPath: AssetImages.iosForward,
                          color: AppColors.green,
                          size: 12,
                        ),
                      ],
                    ),
                  ],
                ).padHorizontal(12),
              ),
          ],
        ),
      ),
    );
  }
}